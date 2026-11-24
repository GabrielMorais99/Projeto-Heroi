class_name PlayerController
extends CharacterBody3D

signal jumped
signal landed
signal dashed
signal dash_ended
signal attack_hit(attack: AttackData, target: Hurtbox)
signal combo_changed(count: int)
signal prescience_dodged(perfect: bool)
signal dimension_selector(open: bool, choice: int)

@export var flash_material: Material
@export var stats: MovementStats
@export var move_set: MoveSet
@onready var health: Health = $Health
@onready var _hurtbox: Hurtbox = $Hurtbox
@onready var _facing: Node3D = $Visual
@onready var _visual: Node3D = $Visual/Model
@onready var _body: MeshInstance3D = $Visual/Model/Body
@onready var _rig: CameraRig = $CameraRig
@onready var _attacks: AttackRunner = $AttackRunner
@onready var edits: EditCaster = $EditCaster

var combo_count: int = 0
var damage_multiplier: float = 1.0
var current_attack_has_hit: bool = false

const DRAG_WINDOW: float = 0.6
const SHIFT_HOLD_TIME: float = 0.2
const SELECTOR_SLOWMO: float = 0.2
const SHIFT_RETRY_TIME: float = 0.2

var is_invulnerable: bool:
	get:
		return _dash_left > 0.0

var facing_direction: Vector3:
	get:
		return -_facing.global_basis.z

var _dash_left: float = 0.0
var _cooldown_left: float = 0.0
var _dash_direction: Vector3
var _air_dash_used: bool = false
var _air_jumps_left: int
var _coyote_left: float = 0.0
var _buffer_left: float = 0.0
var _punch: Tween
var _spawn: Vector3
var _hitstun_left: float = 0.0
var _flash_left: float = 0.0
var _combo_left: float = 0.0
var _previous_health: float
var _tier_multiplier: float = 1.0
# Relógio em tempo de jogo (respeita hitstop/time_scale) para as janelas curtas.
var _clock: float = 0.0
var _dash_started_at: float = -INF
var _prescience_left: float = 0.0
var _counter_left: float = 0.0
# Vítimas recentes do combo: PlaneLock -> instante (_clock) do último acerto.
var _recent_victims: Dictionary = {}
var selecting_dimension: bool = false
var selector_choice: int = 0
var _last_2d_layer: int = 1
var _shift_pressed_usec: int = -1
var _pending_shift: int = -1
var _pending_shift_left: float = 0.0
var _echo: EchoEdit
var _echo_left: float = 0.0


func _ready() -> void:
	_spawn = global_position
	_hurtbox.accepts_hit = _can_receive_hit
	_hurtbox.hit_received.connect(_on_hit_received)
	health.died.connect(_on_died)
	_attacks.move_set = move_set
	_air_jumps_left = stats.air_jumps
	_attacks.attack_started.connect(_on_attack_started)
	_attacks.attack_hit.connect(_on_attack_hit)
	_attacks.attack_ended.connect(_on_attack_ended)
	_previous_health = health.current
	health.changed.connect(_on_health_changed)
	Trust.watch_player(self)
	Trust.tier_changed.connect(_on_trust_tier_changed)
	_on_trust_tier_changed(Trust.get_tier())
	Dimension.dimension_changed.connect(_on_dimension_changed)
	Dimension.layer_changed.connect(_on_layer_changed)
	_hurtbox.layer = Dimension.layer
	if Dimension.is_2d():
		_on_dimension_changed(Dimension.mode)
	_rig.setup(self, stats)
	dashed.connect(_rig.set_dash_fov.bind(true))
	dash_ended.connect(_rig.set_dash_fov.bind(false))


func get_move_direction() -> Vector3:
	if Dimension.is_2d():
		return Dimension.plane_axis * Input.get_axis("move_left", "move_right")
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return _rig.global_basis * Vector3(input.x, 0.0, input.y)


func _constrain_velocity(v: Vector3) -> Vector3:
	if Dimension.is_2d():
		return Dimension.plane_axis * v.dot(Dimension.plane_axis) + Vector3.UP * v.y
	return v


func _on_dimension_changed(new_mode: Dimension.Mode) -> void:
	if new_mode != Dimension.Mode.TWO_D:
		return
	global_position = Dimension.project_to_plane(global_position)
	reset_physics_interpolation()
	velocity = _constrain_velocity(velocity)
	var axis := Dimension.plane_axis
	var facing := -axis if facing_direction.dot(axis) < 0.0 else axis
	_face(facing, 0.0)
	if _dash_left > 0.0:
		var along := _dash_direction.dot(axis)
		_dash_direction = facing if absf(along) < 0.35 else axis * signf(along)


func _unhandled_input(event: InputEvent) -> void:
	if health.is_dead() or _hitstun_left > 0.0:
		return
	if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	for action: StringName in [&"attack_light", &"attack_heavy"]:
		if event.is_action_pressed(action):
			_attacks.buffer_input(action)
			return
	if selecting_dimension and event is InputEventKey and event.pressed:
		var number := (event as InputEventKey).physical_keycode - KEY_1
		if number >= 0 and number < Dimension.layer_count():
			_set_selector_choice(number)
			get_viewport().set_input_as_handled()
			return
	if _attacks.is_attacking():
		for action: StringName in [&"dash", &"jump"]:
			if event.is_action_pressed(action):
				_attacks.buffer_input(action)
				return


# Presciência (GDD 4.1): decide se o golpe conecta. Dash recém-iniciado = desvio
# perfeito; Confiança no tier mínimo = desvio automático com custo; senão, acerta.
func _can_receive_hit(hit: HitData) -> bool:
	if health.is_dead() or _prescience_left > 0.0:
		return false
	var rules := Trust.rules
	if is_invulnerable:
		if _clock - _dash_started_at <= rules.perfect_dodge_window:
			_prescience_dodge(hit, true)
		return false
	if Trust.get_tier() >= rules.prescience_min_tier:
		_prescience_dodge(hit, false)
		return false
	return true


func _prescience_dodge(hit: HitData, perfect: bool) -> void:
	var rules := Trust.rules
	_prescience_left = rules.prescience_invulnerability
	_spawn_afterimage()
	if perfect:
		_counter_left = rules.counter_window
		_apply_damage_multiplier()
		Trust.add(rules.perfect_dodge_bonus, &"perfect_dodge")
	else:
		var away := global_position - hit.attacker.global_position
		away.y = 0.0
		var step: Vector3
		if Dimension.is_2d():
			var side := signf(away.dot(Dimension.plane_axis))
			step = Dimension.plane_axis * (side if side != 0.0 else -signf(facing_direction.dot(Dimension.plane_axis)))
		else:
			var lateral := Vector3.UP.cross(away.normalized() if not away.is_zero_approx() else facing_direction)
			if lateral.dot(get_move_direction()) < 0.0:
				lateral = -lateral
			step = (lateral + away.normalized() * 0.5).normalized()
		move_and_collide(step * rules.prescience_step)
		if Dimension.is_2d():
			global_position = Dimension.project_to_plane(global_position)
		reset_physics_interpolation()
		Trust.add(-rules.prescience_cost, &"prescience")
	TimeControl.hitstop(0.12, 0.25)
	prescience_dodged.emit(perfect)


func _spawn_afterimage() -> void:
	_spawn_afterimage_at(_visual.global_transform, 0.45, 0.3)


func _spawn_afterimage_at(where: Transform3D, start_alpha: float, duration: float) -> Node3D:
	var ghost := _visual.duplicate(0) as Node3D
	SteppedVisual.highlight_model(ghost)
	var ghost_body := ghost.get_node_or_null(^"Body") as GeometryInstance3D
	if ghost_body:
		ghost_body.material_override = null
		ghost_body.scale = Vector3.ONE
	get_parent().add_child(ghost)
	ghost.global_transform = where
	ghost.reset_physics_interpolation()
	_set_ghost_alpha(start_alpha, ghost)
	var fade := ghost.create_tween()
	fade.tween_method(_set_ghost_alpha.bind(ghost), start_alpha, 1.0, duration)
	fade.tween_callback(ghost.queue_free)
	return ghost


func _set_ghost_alpha(alpha: float, ghost: Node) -> void:
	for child in ghost.get_children():
		if child is GeometryInstance3D:
			(child as GeometryInstance3D).transparency = alpha
		_set_ghost_alpha(alpha, child)


func _on_layer_changed(new_layer: int, _previous_layer: int) -> void:
	_hurtbox.layer = new_layer
	if new_layer != 0:
		_last_2d_layer = new_layer


# Estalo: toque rápido alterna entre o Real e a última dimensão 2D (no 2D, toque
# sempre volta ao Real). Segurar abre o seletor em câmera lenta; soltar confirma.
# Devolve a camada pedida neste frame, ou -1.
func _read_shift_input() -> int:
	var now := Time.get_ticks_usec()
	if Input.is_action_just_pressed("dimension_shift"):
		_shift_pressed_usec = now
	if _shift_pressed_usec >= 0 and not selecting_dimension \
			and Input.is_action_pressed("dimension_shift") \
			and (now - _shift_pressed_usec) / 1_000_000.0 >= SHIFT_HOLD_TIME:
		_open_selector()
	if selecting_dimension:
		var pick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if pick.length() > 0.6:
			var count := Dimension.layer_count()
			var angle := fposmod(atan2(pick.x, -pick.y), TAU)
			_set_selector_choice(roundi(angle / (TAU / count)) % count)
	if _shift_pressed_usec >= 0 and not Input.is_action_pressed("dimension_shift"):
		_shift_pressed_usec = -1
		if selecting_dimension:
			_close_selector()
			return selector_choice
		return 0 if Dimension.layer != 0 else _last_2d_layer
	return -1


func _open_selector() -> void:
	selecting_dimension = true
	selector_choice = _last_2d_layer if Dimension.layer == 0 else 0
	TimeControl.set_slowmo(SELECTOR_SLOWMO)
	dimension_selector.emit(true, selector_choice)


func _close_selector() -> void:
	selecting_dimension = false
	TimeControl.clear_slowmo()
	dimension_selector.emit(false, selector_choice)


func _set_selector_choice(choice: int) -> void:
	if choice != selector_choice:
		selector_choice = choice
		dimension_selector.emit(true, selector_choice)


# Dimension Cancel: durante um combo, quem levou golpe do herói há pouco e ainda
# está atordoado (hitstun/lançado/no chão) é arrastado para a camada nova.
func _drag_victims() -> void:
	if combo_count > 0:
		for key: Variant in _recent_victims.keys():
			if not is_instance_valid(key):
				continue
			var victim := key as PlaneLock
			var body := victim.get_parent()
			var stunned: bool = body.call(&"is_stunned") if body.has_method(&"is_stunned") else true
			if stunned and _clock - float(_recent_victims[key]) <= DRAG_WINDOW:
				victim.drag_to(Dimension.layer)
	_recent_victims.clear()


func arm_echo(edit: EchoEdit) -> void:
	_echo = edit
	_echo_left = edit.window


# Eco: repete o golpe no lugar e na orientação em que ele acertou, com parte do dano.
func _play_echo(edit: EchoEdit, attack: AttackData, where: Transform3D, layer: int) -> void:
	var ghost := _spawn_afterimage_at(where, 0.35, edit.delay + 0.25)
	await get_tree().create_timer(edit.delay, false).timeout
	if not is_inside_tree() or Dimension.layer != layer:
		return
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = _attacks.target_mask
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = attack.hitbox_size
	shape.shape = box
	area.add_child(shape)
	get_parent().add_child(area)
	area.global_transform = where
	area.position += where.basis * Vector3(attack.hitbox_offset.x, attack.hitbox_offset.y, -attack.hitbox_offset.z)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var landed := false
	for found: Area3D in area.get_overlapping_areas():
		var target := found as Hurtbox
		if not target or is_ancestor_of(target):
			continue
		var hit := HitData.new()
		hit.attack = attack
		hit.attacker = self
		hit.layer = layer
		hit.damage = attack.damage * edit.damage_ratio * damage_multiplier
		hit.hitstun = attack.hitstun_frames / 60.0
		var push := attack.knockback
		hit.knockback_world = where.basis * Vector3(push.x, push.y, -push.z)
		if target.receive_hit(hit):
			landed = true
	area.queue_free()
	if is_instance_valid(ghost):
		ghost.scale = Vector3.ONE * 1.08
	if landed:
		combo_count += 1
		_combo_left = Trust.rules.combo_timeout
		combo_changed.emit(combo_count)
		TimeControl.hitstop(attack.hitstop_frames / 60.0)


func _apply_damage_multiplier() -> void:
	var counter := Trust.rules.counter_damage_multiplier if _counter_left > 0.0 else 1.0
	damage_multiplier = _tier_multiplier * counter
	_attacks.damage_multiplier = damage_multiplier


func _on_hit_received(hit: HitData) -> void:
	_attacks.cancel()
	_buffer_left = 0.0
	_coyote_left = 0.0
	velocity = _constrain_velocity(hit.knockback_world)
	_hitstun_left = hit.hitstun
	_flash_left = 0.08
	_body.material_override = flash_material
	health.damage(hit.damage)


func _on_died() -> void:
	_attacks.cancel()
	if selecting_dimension:
		_close_selector()
	_shift_pressed_usec = -1
	_pending_shift = -1
	hide()
	await get_tree().create_timer(1.0).timeout
	global_position = _spawn
	reset_physics_interpolation()
	Dimension.force_layer(0)
	velocity = Vector3.ZERO
	_prescience_left = 0.0
	_counter_left = 0.0
	_recent_victims.clear()
	_echo = null
	_echo_left = 0.0
	_apply_damage_multiplier()
	_hitstun_left = 0.0
	_flash_left = 0.0
	_body.material_override = null
	_dash_left = 0.0
	_cooldown_left = 0.0
	_coyote_left = 0.0
	_buffer_left = 0.0
	_air_dash_used = false
	_air_jumps_left = stats.air_jumps
	_attacks.reset_air_route()
	health.restore()
	show()


func _physics_process(delta: float) -> void:
	if health.is_dead() or delta <= 0.0:
		return
	if combo_count > 0:
		_combo_left = maxf(0.0, _combo_left - delta)
		if _combo_left == 0.0:
			_reset_combo()
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		if _flash_left == 0.0:
			_body.material_override = null
	_clock += delta
	if _echo_left > 0.0:
		_echo_left = maxf(0.0, _echo_left - delta)
		if _echo_left == 0.0:
			_echo = null
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	_prescience_left = maxf(0.0, _prescience_left - delta)
	if _counter_left > 0.0:
		_counter_left = maxf(0.0, _counter_left - delta)
		if _counter_left == 0.0:
			_apply_damage_multiplier()
	var shift_target := _read_shift_input()
	if shift_target >= 0:
		_pending_shift = shift_target
		_pending_shift_left = SHIFT_RETRY_TIME
	elif _pending_shift >= 0:
		_pending_shift_left = maxf(0.0, _pending_shift_left - delta)
		if _pending_shift_left == 0.0:
			_pending_shift = -1
	if _hitstun_left > 0.0:
		_hitstun_left = maxf(0.0, _hitstun_left - delta)
		velocity.y -= stats.gravity * delta
		var was_grounded := is_on_floor()
		_slide(was_grounded)
		return
	var grounded := is_on_floor()
	var shift_input := shift_target >= 0
	var jump_input := Input.is_action_just_pressed("jump")
	var dash_input := Input.is_action_just_pressed("dash")
	_attacks.process_attack(delta, grounded, shift_input or jump_input or dash_input, is_invulnerable)
	var cancel_action := _attacks.cancel_action
	var free_to_act := not _attacks.is_attacking()
	if _pending_shift >= 0 and (free_to_act or _attacks.can_cancel()):
		var target := _pending_shift
		_pending_shift = -1
		if Dimension.request_shift_to(target, global_position, _rig.global_basis.x):
			if _attacks.is_attacking():
				_attacks.cancel()
			_drag_victims()
	if Input.is_action_just_pressed("edit_next"):
		edits.cycle(1)
	if Input.is_action_just_pressed("edit_prev"):
		edits.cycle(-1)
	if Input.is_action_just_pressed("edit_cast") and (free_to_act or _attacks.can_cancel()):
		edits.try_cast()
	var direction := Vector3.ZERO if selecting_dimension else get_move_direction()
	var jump_pressed := cancel_action == &"jump" or (free_to_act and jump_input)
	if jump_input and free_to_act:
		_buffer_left = stats.jump_buffer_time
	if grounded:
		_coyote_left = stats.coyote_time

	var dash_pressed := cancel_action == &"dash" or (free_to_act and dash_input)
	if dash_pressed and _dash_left <= 0.0 and _cooldown_left <= 0.0:
		if stats.dash_duration > 0.0 and (grounded or not _air_dash_used):
			_attacks.consume_cancel(&"dash")
			if free_to_act:
				_attacks.preserve_attack_for_dash(stats.dash_duration)
			var dash_facing := facing_direction if direction.is_zero_approx() else direction
			_dash_direction = _constrain_velocity(dash_facing).normalized()
			_dash_left = stats.dash_duration
			_dash_started_at = _clock
			_air_dash_used = not grounded
			dashed.emit()

	var dashing := _dash_left > 0.0
	if dashing:
		velocity = _dash_direction * stats.dash_speed
		_face(_dash_direction, delta)
	else:
		_move_horizontal(direction, grounded, delta)
		var attack := _attacks.current_attack
		if attack and _attacks.just_activated and attack.downward_speed > 0.0:
			velocity.y = -attack.downward_speed
		elif attack and not grounded and (attack.air_hang or (attack.downward_speed > 0.0 and _attacks.is_in_startup())):
			velocity.y = 0.0
		elif not grounded:
			var gravity_scale := stats.fall_gravity_multiplier if velocity.y <= 0.0 else 1.0
			velocity.y -= stats.gravity * gravity_scale * delta
		var can_ground_jump := grounded or _coyote_left > 0.0
		var wants_jump := jump_pressed or _buffer_left > 0.0
		if wants_jump and (not attack or _attacks.can_cancel()) and (can_ground_jump or _air_jumps_left > 0):
			_attacks.consume_cancel(&"jump")
			_attacks.reset_air_route()
			if not can_ground_jump:
				_air_jumps_left -= 1
			_coyote_left = 0.0
			_buffer_left = 0.0
			velocity.y = stats.jump_speed
			if not Input.is_action_pressed("jump"):
				velocity.y *= stats.jump_cut_multiplier
			jumped.emit()
		elif velocity.y > 0.0 and Input.is_action_just_released("jump"):
			velocity.y *= stats.jump_cut_multiplier

	_slide(grounded)
	if dashing:
		_dash_left = maxf(0.0, _dash_left - delta)
		if _dash_left <= 0.0:
			var exit_speed := Vector2(velocity.x, velocity.z).limit_length(stats.move_speed)
			velocity.x = exit_speed.x
			velocity.z = exit_speed.y
			_cooldown_left = stats.dash_cooldown
			dash_ended.emit()
	if not grounded:
		_coyote_left = maxf(0.0, _coyote_left - delta)
	_buffer_left = maxf(0.0, _buffer_left - delta)


func _slide(grounded: bool) -> void:
	velocity = _constrain_velocity(velocity)
	move_and_slide()
	if Dimension.is_2d():
		global_position = Dimension.project_to_plane(global_position)
	if is_on_floor() and not grounded:
		_attacks.reset_air_route()
		_air_jumps_left = stats.air_jumps
		_air_dash_used = false
		landed.emit()


func _move_horizontal(direction: Vector3, grounded: bool, delta: float) -> void:
	if _attacks.is_attacking():
		var motion := direction * stats.move_speed * _attacks.get_move_multiplier()
		motion += facing_direction * _attacks.get_lunge_speed()
		velocity.x = motion.x
		velocity.z = motion.z
		return
	var rate := stats.ground_acceleration if grounded else stats.air_acceleration
	if direction.is_zero_approx():
		rate = stats.ground_deceleration if grounded else stats.air_deceleration
	else:
		_face(direction, delta)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * stats.move_speed, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func _on_attack_started(_attack: AttackData) -> void:
	var direction := get_move_direction()
	if not direction.is_zero_approx():
		_face(direction, 0.0)
	if _punch:
		_punch.kill()
	_body.scale = Vector3.ONE
	_punch = create_tween()
	_punch.tween_property(_body, "scale", Vector3(1.12, 0.92, 1.12), 0.04)
	_punch.tween_property(_body, "scale", Vector3.ONE, 0.06)


func _on_attack_hit(attack: AttackData, target: Hurtbox) -> void:
	current_attack_has_hit = true
	if _echo and _echo_left > 0.0:
		var echo := _echo
		_echo = null
		_echo_left = 0.0
		_play_echo(echo, attack, _facing.global_transform, Dimension.layer)
	var victim := target.get_parent().get_node_or_null(^"PlaneLock") as PlaneLock
	if victim:
		_recent_victims[victim] = _clock
	combo_count += 1
	_combo_left = Trust.rules.combo_timeout
	combo_changed.emit(combo_count)
	attack_hit.emit(attack, target)


func _on_attack_ended() -> void:
	current_attack_has_hit = false


func _on_health_changed(current: float, _max_health: float) -> void:
	var took_damage := current < _previous_health
	_previous_health = current
	if took_damage:
		_reset_combo()


func _reset_combo() -> void:
	_combo_left = 0.0
	if combo_count > 0:
		combo_count = 0
		combo_changed.emit(combo_count)


func _on_trust_tier_changed(tier: int) -> void:
	_tier_multiplier = Trust.rules.damage_by_tier[tier]
	_apply_damage_multiplier()


func _face(direction: Vector3, delta: float) -> void:
	var yaw := atan2(-direction.x, -direction.z)
	if Dimension.is_2d() or delta == 0.0:
		var previous_yaw := _facing.rotation.y
		_facing.rotation.y = yaw
		if not is_equal_approx(previous_yaw, yaw):
			_facing.reset_physics_interpolation()
		return
	_facing.rotation.y = lerp_angle(_facing.rotation.y, yaw, 1.0 - exp(-stats.turn_speed * delta))
