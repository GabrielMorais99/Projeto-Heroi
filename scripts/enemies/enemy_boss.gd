class_name EnemyBoss
extends EnemyIntruder

enum Action { NONE, COMBO_CORTE, INVESTIDA, RECORTE, CORTE_SECO }

## Disparo sem golpe corpo a corpo (o Recorte): o visual toca o arremesso por este sinal.
signal shot_fired(attack: AttackData)

const PHASE_TRANSITION: float = 0.8
const FLINCH_TIME: float = 0.4

@onready var config := stats as BossStats
@onready var _rush_line: MeshInstance3D = $Visual/RushLine
@onready var _pull_timer: Timer = $PullTimer
@onready var _phase_timer: Timer = $PhaseTimer

var phase: int = 1
var action: Action = Action.NONE
var _cut_index: int = 0
var _poise_damage: float = 0.0
var _rush_direction: Vector3
var _rush_left: float
var _pulling_behind: bool = false


func _ready() -> void:
	super._ready()
	health.changed.connect(_on_health_changed)
	_pull_timer.timeout.connect(_on_pull_timer)
	_phase_timer.timeout.connect(_end_transition)


func _holds_token() -> bool:
	return false


func _passes_through_hero() -> bool:
	return state == State.ATTACK and action == Action.INVESTIDA


func _can_receive_hit() -> bool:
	return visible and _phase_timer.is_stopped() and super._can_receive_hit()


func _on_health_changed(current: float, maximum: float) -> void:
	if current <= 0.0:
		return
	var next := phase
	while next <= config.phase_thresholds.size() and current / maximum <= config.phase_thresholds[next - 1]:
		next += 1
	if next == phase:
		return
	phase = next
	_poise_damage = 0.0
	_set_state(State.IDLE)
	velocity = Vector3.ZERO
	_flash_left = 0.0
	_body.material_override = flash_material
	_phase_timer.start(PHASE_TRANSITION)
	TimeControl.hitstop(0.2)
	get_tree().call_group(&"hud", &"show_alert", "FASE %d" % phase)
	if phase == 3:
		_pull_timer.start(config.pull_cooldown)


func _end_transition() -> void:
	if state != State.DEAD:
		_body.material_override = null


func stun(duration: float) -> bool:
	if _phase_timer.is_stopped() and config.poise_per_phase[phase - 1] <= 0.0:
		return super.stun(duration)
	return false


func _react_to_hit(hit: HitData) -> void:
	if not _phase_timer.is_stopped():
		return
	if config.poise_per_phase[phase - 1] > 0.0:
		_poise_damage += hit.damage
		if _poise_damage >= config.poise_per_phase[phase - 1]:
			_poise_damage = 0.0
			velocity = Vector3.ZERO
			_set_state(State.HITSTUN, FLINCH_TIME)
	elif phase >= config.launchable_from_phase:
		super._react_to_hit(hit)
	else:
		_set_state(State.HITSTUN, hit.hitstun)


func _chase(offset: Vector3, delta: float) -> void:
	var along := offset.dot(Dimension.plane_axis)
	var direction := Dimension.plane_axis * signf(along)
	if not direction.is_zero_approx():
		_face(direction, delta)
	var distance := absf(along)
	var above_melee := offset.y > 1.5
	var can_rush := not above_melee and distance <= config.rush_distance - PlaneLock.MIN_PLAYER_DISTANCE
	var can_shoot := phase >= 2 and (above_melee or distance < config.projectile.speed * config.projectile.lifetime)
	if not is_on_floor() or (not can_rush and not can_shoot):
		if above_melee and distance <= stats.attack_range:
			direction = Vector3.ZERO
		_steer(direction * stats.move_speed * config.phase_speed_multiplier[phase - 1], delta)
		return
	# De perto ela prefere o combo. De longe, alterna a investida com o tiro.
	var close := not above_melee and distance <= stats.attack_range
	var weights := PackedFloat32Array([5.0 if close else 0.0, 1.0 if can_rush else 0.0, 0.0])
	if can_shoot:
		weights[2] = 1.0 if close else 3.0
	var choices: Array[Action] = [Action.COMBO_CORTE, Action.INVESTIDA, Action.RECORTE]
	action = choices[_rng.rand_weighted(weights)]
	_cut_index = 0
	_set_state(State.WINDUP, stats.windup_time)
	if action == Action.INVESTIDA:
		_rush_direction = -_visual.global_basis.z
		_rush_left = minf(distance + PlaneLock.MIN_PLAYER_DISTANCE, config.rush_distance)
		_rush_line.scale.z = _rush_left
		_rush_line.position.z = -_rush_left * 0.5
		_rush_line.show()


func _begin_attack() -> void:
	_set_state(State.ATTACK)
	_clear_windup()
	match action:
		Action.COMBO_CORTE:
			_attacks.start_attack(config.cuts[_cut_index])
		Action.INVESTIDA:
			_attacks.start_attack(config.rush)
		Action.RECORTE:
			var hit_targets: Dictionary[int, bool] = {}
			var height := config.projectile.size.y * 0.5 + Projectile.GROUND_CLEARANCE
			var origin := global_position + Vector3.UP * height
			for side: float in [-1.0, 1.0]:
				var direction := Dimension.plane_axis * side
				var shot := Projectile.new()
				add_child(shot)
				shot.attack_hit.connect(_attacks.attack_hit.emit)
				shot.launch(origin, direction, _plane.layer, config.projectile, hit_targets, 0.9)
			shot_fired.emit(config.projectile.attack)
			_recover()


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if state == State.ATTACK and action == Action.INVESTIDA and (_rush_left <= 0.0 or is_on_wall()):
		velocity.x = 0.0
		velocity.z = 0.0
		_recover()


func _tick_attack(delta: float) -> void:
	if action == Action.INVESTIDA:
		# Mantém o frame ativo até o fim do deslocamento ou o contato com a parede.
		_attacks.process_attack(delta if _attacks.is_in_startup() else 0.0, is_on_floor())
		var step := minf(config.rush.lunge_speed * delta, _rush_left)
		_rush_left -= step
		velocity.x = _rush_direction.x * step / delta
		velocity.z = _rush_direction.z * step / delta
		return
	_attacks.process_attack(delta, is_on_floor())
	if _attacks.is_attacking():
		return
	if action == Action.COMBO_CORTE and not _attack_missed and _cut_index + 1 < config.cuts.size():
		_cut_index += 1
		_face(_player.global_position - global_position, delta)
		_set_state(State.WINDUP, stats.windup_time)
	else:
		_recover()


func _recover() -> void:
	_set_state(State.RECOVER, stats.attack_cooldown / config.phase_speed_multiplier[phase - 1] + _whiff_duration())


func _set_state(next: State, duration: float = 0.0) -> void:
	if next not in [State.WINDUP, State.ATTACK]:
		action = Action.NONE
		_clear_windup()
	super._set_state(next, duration)


func _clear_windup() -> void:
	super._clear_windup()
	_rush_line.hide()


func _breach_offset() -> float:
	return -breach_distance if _pulling_behind else breach_distance


func _on_hero_layer_changed(new_layer: int, previous_layer: int) -> void:
	if action == Action.CORTE_SECO:
		action = Action.NONE
		_pull_timer.start(config.pull_cooldown)
	super._on_hero_layer_changed(new_layer, previous_layer)


func _on_pull_timer() -> void:
	if state == State.DEAD:
		return
	if _plane.is_home(Dimension.layer) or not is_instance_valid(_player) or _player.health.is_dead() \
			or phase != 3 or _edit.frozen or is_stunned() or not _phase_timer.is_stopped():
		if action == Action.CORTE_SECO:
			action = Action.NONE
		_pull_timer.start(config.pull_cooldown)
	elif action == Action.CORTE_SECO:
		_pulling_behind = true
		if not Dimension.is_2d():
			Dimension.plane_origin = _player.global_position
		Dimension.force_layer(_plane.layer)
		_pulling_behind = false
	else:
		action = Action.CORTE_SECO
		_pull_timer.start(config.pull_warning)


func _on_died() -> void:
	_pull_timer.stop()
	_phase_timer.stop()
	get_tree().call_group(&"hud", &"show_alert", "MONTAGEM DESFEITA")
	super._on_died()
