class_name PlayerController
extends CharacterBody3D

signal jumped
signal landed
signal dashed
signal dash_ended
signal attack_hit(attack: AttackData, target: Hurtbox)
signal combo_changed(count: int)
signal prescience_dodged(perfect: bool)
## Quem atacou no desvio que acabou de acontecer (sai antes de prescience_dodged).
signal dodged_attacker(attacker: Node3D)
signal attack_dodged(attacker: Node3D, perfect: bool)
signal dimension_selector(open: bool, choice: int)
signal edit_selector(open: bool, choice: int)
## Modo Desenho: o herói vira desenho chapado no mundo 3D, com a câmera normal.
signal paper_changed(active: bool)
## Estalo de realidade: `kind` diz o que ele fez (paper, pause, echo, invert, banish, teleport).
signal reality_snap(kind: StringName)
signal dimension_cut(attack: AttackData)
signal sword_changed(sword: SwordData)
## Modo parede: no modo Desenho, o herói entra numa parede e anda pela superfície dela.
signal wall_changed(active: bool)

@export var flash_material: Material
@export var stats: MovementStats
@export var move_set: MoveSet
## Combo fácil: segurar o botão de golpe por este tempo (s) repete o golpe e segue a rota.
@export var hold_to_combo: bool = true
@export var hold_combo_delay: float = 0.22
## Seletor de dimensões: quanto o mouse precisa andar (px) para escolher uma fatia.
@export var selector_mouse_radius: float = 50.0
## Estalo: inimigos até esta distância (m) vão junto para a dimensão nova. 0 desliga.
@export var shift_pull_radius: float = 7.0
## Toque no Estalo liga e desliga o modo Desenho; segurar abre a roda de dimensões.
## Com false, o toque troca entre o Real e a última dimensão 2D (regra antiga, usada nos testes).
@export var tap_snap_paper: bool = true
## Estalo de realidade: quanto tempo (s) depois de um chute ele ainda conta como parte do combo.
@export var reality_combo_window: float = 1.2
@export var reality_reach: float = 5.0
## Alcance para trazer de volta os exilados (desenhos de outra dimensão).
@export var recall_reach: float = 10.0
@export var blink_gap: float = 1.25
@export var teleport_distance: float = 9.0
@export var teleport_height: float = 3.5
## Velocidade (m/s) andando dentro da parede.
@export var wall_speed: float = 5.0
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
const GRUNT_CAPSULE_RADIUS: float = 0.36
const SHIFT_RETRY_TIME: float = 0.2

var is_invulnerable: bool:
	get:
		return _dash_left > 0.0

var facing_direction: Vector3:
	get:
		return -_facing.global_basis.z

var paste_aim: PasteAim
## Atalho 1–4 apertado, esperando o momento de lançar (buffer curto, como os golpes).
var _quick_pending: int = -1
var _quick_pending_left: float = 0.0
const QUICK_BUFFER: float = 0.2
## Botões que confirmaram a mira: o segurar-para-combo só volta depois de soltar.
var _hold_blocked: Dictionary[StringName, bool] = {}
var mark_marker: TeleportMarker
var mark_position: Vector3
var mark_layer: int = -1
## Corrida: liga sozinha depois de `run_after` s com o direcional cheio (ou saindo do dash
## com o direcional) e desliga ao soltar o direcional (ou voltar o analógico para a
## caminhada). Shift é só o dash. `_move_held` é há quanto tempo (s) o direcional está cheio.
var _running: bool = false
var _pivoting: bool = false
## Virada na hora (sem pivô): o corpo gira rápido até apontar para a velocidade nova.
var _flipping: bool = false
var _move_held: float = 0.0
## Velocidade de queda (m/s) no último pouso, gravada antes do sinal `landed`.
var landing_speed: float = 0.0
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
var _sword: SwordData
var sword: SwordData:
	get:
		return _sword
var sword_left: float = 0.0
var transformed: bool = false
var _attack_target: EnemyGrunt
var _attack_has_step: bool
var _attack_step_velocity: Vector3
var _attack_momentum: Vector3
var _attack_heading: Vector3
var _attack_turn_left: float
var _previous_health: float
var _tier_multiplier: float = 1.0
# Relógio em tempo de jogo (respeita hitstop/time_scale) para as janelas curtas.
var _clock: float = 0.0
var _dash_started_at: float = -INF
var _last_dodge_perfect: bool = false
var _prescience_left: float = 0.0
var _counter_left: float = 0.0
# Vítimas recentes do combo: PlaneLock -> instante (_clock) do último acerto.
var _recent_victims: Dictionary = {}
var selecting_dimension: bool = false
var selector_choice: int = 0
var _last_2d_layer: int = 1
var _shift_pressed_usec: int = -1
var _selector_mouse: Vector2 = Vector2.ZERO
var selecting_edit: bool = false
var paper_mode: bool = false
var _wall_time: float = 0.0
var wall_mode: bool = false
## Eixos do desenho no chão (Modo Desenho fora da parede): no papel só existem "lado" e
## "cima". Fixados ao entrar no modo, pela câmera: cima = para longe dela, lado = direita.
var paper_up: Vector3 = Vector3.FORWARD
var paper_side: Vector3 = Vector3.RIGHT
var wall_normal: Vector3 = Vector3.BACK
var _edit_from_wheel: bool = false
var _last_hit_attack: StringName
var _last_hit_clock: float = -INF
var _edit_pressed_usec: int = -1
var _attack_hold: Dictionary[StringName, float] = {}
var _pending_shift: int = -1
var _pending_shift_left: float = 0.0
var _echo: EchoEdit
var _echo_left: float = 0.0


func _ready() -> void:
	edits.edit_cast.connect(func(edit: RealityEdit) -> void: reality_snap.emit(edit.id))
	_spawn = global_position
	if OS.get_cmdline_user_args().has("--classic-snap"):
		tap_snap_paper = false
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


# Com o seletor aberto, o mouse escolhe a dimensão (e não gira a câmera).
func _input(event: InputEvent) -> void:
	if paste_aim != null and event.is_action_pressed(&"attack_light"):
		_hold_blocked[&"attack_light"] = true
	if paste_aim != null and paste_aim.read_input(event):
		get_viewport().set_input_as_handled()
		return
	if not (selecting_dimension or selecting_edit) or not event is InputEventMouseMotion:
		return
	var moved := (event as InputEventMouseMotion).screen_relative
	_selector_mouse = (_selector_mouse + moved).limit_length(selector_mouse_radius * 1.6)
	if _selector_mouse.length() >= selector_mouse_radius:
		var count := Dimension.layer_count() if selecting_dimension else edits.slots.size()
		var angle := fposmod(atan2(_selector_mouse.x, -_selector_mouse.y), TAU)
		var pick := roundi(angle / (TAU / maxi(count, 1))) % maxi(count, 1)
		if selecting_dimension:
			_set_selector_choice(pick)
		else:
			_set_edit_choice(pick)
	get_viewport().set_input_as_handled()


func _set_edit_choice(pick: int) -> void:
	if pick != edits.selected and pick < edits.slots.size():
		edits.cycle(pick - edits.selected)
		edit_selector.emit(true, edits.selected)


# Edição de Realidade com a mesma lógica do Estalo: toque lança a Edição atual; segurar
# abre a roda em câmera lenta (mouse, WASD ou números escolhem) e soltar lança a escolhida.
func _read_edit_input() -> bool:
	var now := Time.get_ticks_usec()
	if Input.is_action_just_pressed("edit_cast"):
		_edit_pressed_usec = now
	if _edit_pressed_usec >= 0 and not selecting_edit and not selecting_dimension \
			and Input.is_action_pressed("edit_cast") \
			and (now - _edit_pressed_usec) / 1_000_000.0 >= SHIFT_HOLD_TIME:
		selecting_edit = true
		_selector_mouse = Vector2.ZERO
		TimeControl.set_slowmo(SELECTOR_SLOWMO)
		edit_selector.emit(true, edits.selected)
	if selecting_edit:
		var pick := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if pick.length() > 0.6:
			var count := maxi(edits.slots.size(), 1)
			_set_edit_choice(roundi(fposmod(atan2(pick.x, -pick.y), TAU) / (TAU / count)) % count)
	if _edit_pressed_usec >= 0 and not Input.is_action_pressed("edit_cast"):
		_edit_pressed_usec = -1
		_edit_from_wheel = selecting_edit
		if selecting_edit:
			selecting_edit = false
			TimeControl.clear_slowmo()
			edit_selector.emit(false, edits.selected)
		return true
	return false


# Estalo de realidade: lança a Edição selecionada. Segurando a tecla, a roda escolhe qual;
# no toque, repete a última escolhida. Com o tempo parado, a Pausa solta o tempo.
func _cast_reality() -> void:
	if edits.slots.is_empty():
		return
	var edit := edits.slots[edits.selected]
	if edit.id == &"pause" and release_time():
		return
	edits.try_cast()


## Interrompe o golpe em andamento (ex.: ao abrir a mira do Recortar e colar).
func cancel_attack() -> void:
	_attacks.cancel()


## Atalho 1–4: lança o poder daquele atalho na hora (a Pausa, com o tempo parado, solta).
func _cast_quick(quick: int) -> void:
	var edit := edits.quick_edit(quick)
	if edit == null:
		return
	if edit.id == &"pause" and release_time():
		return
	edits.try_cast_edit(edit)


func is_time_stopped() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"edit_targets"):
		var target := node as EditTarget
		# Os recortados pela mira e os suspensos pelo Estalo Apontado estão congelados,
		# mas o tempo não foi parado pela Pausa.
		if target and target.frozen and not target.suspended and not (paste_aim != null and paste_aim.holds(target)):
			return true
	return false


## Solta todos os inimigos congelados. Devolve false se ninguém estava congelado.
func release_time() -> bool:
	if not is_time_stopped():
		return false
	for node: Node in get_tree().get_nodes_in_group(&"edit_targets"):
		var target := node as EditTarget
		if target and target.frozen and not target.suspended:
			target.unfreeze()
	reality_snap.emit(&"resume")
	return true


# Quem o estalo alcança: os atingidos há pouco; sem eles, quem estiver por perto.
func reality_targets() -> Array[PlaneLock]:
	var targets: Array[PlaneLock] = []
	for key: Variant in _recent_victims.keys():
		if not is_instance_valid(key) or _clock - float(_recent_victims[key]) > reality_combo_window:
			continue
		var plane := key as PlaneLock
		var enemy := plane.get_parent() as EnemyGrunt
		if plane.is_with_hero() and (not enemy or (enemy.is_visible_in_tree() and not enemy.health.is_dead())):
			targets.append(plane)
	if targets.is_empty():
		for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
			var lock := enemy.get_node_or_null(^"PlaneLock") as PlaneLock
			var body := enemy as Node3D
			if lock and body and lock.is_with_hero() and body.global_position.distance_to(global_position) <= reality_reach:
				targets.append(lock)
	return targets


# Inimigos exilados (desenhos congelados de outra dimensão) ao alcance dos poderes.
func exiled_in_reach(reach: float = -1.0) -> Array[PlaneLock]:
	if reach < 0.0:
		reach = recall_reach
	var found: Array[PlaneLock] = []
	for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
		var lock := enemy.get_node_or_null(^"PlaneLock") as PlaneLock
		var body := enemy as Node3D
		if lock and body and lock.is_drawn() and body.global_position.distance_to(global_position) <= reach:
			found.append(lock)
	return found


# Traz o exilado de volta e o solta no ar, pronto para o combo.
func recall_target(target: PlaneLock) -> void:
	target.recall()
	var enemy := target.get_parent()
	if enemy.has_method(&"pop_from_exile"):
		enemy.call(&"pop_from_exile")


# Joga o alvo numa dimensão onde o herói não está; ele fica lá congelado até ser trazido de volta.
func banish_target(target: PlaneLock) -> void:
	var count := Dimension.layer_count()
	if count < 2:
		return
	# Sempre uma dimensão 2D: a última usada, ou outra 2D se o herói já estiver nela.
	for step in count - 1:
		var away := (_last_2d_layer - 1 + step) % (count - 1) + 1
		if away != Dimension.layer and not target.is_home(away):
			target.exile(away)
			return


func aimed_enemy(max_distance: float = 12.0) -> Node3D:
	var forward := -_rig.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var best: EnemyGrunt
	var nearest: EnemyGrunt
	var best_score := INF
	var best_distance := INF
	var near_distance := max_distance if Dimension.is_2d() else minf(6.0, max_distance)
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyGrunt
		if not enemy or enemy.health.is_dead() or not enemy.is_visible_in_tree():
			continue
		var plane := enemy.get_node(^"PlaneLock") as PlaneLock
		var offset := enemy.global_position - global_position
		var distance := offset.length()
		if not plane.is_with_hero() or distance > max_distance:
			continue
		if distance <= near_distance:
			nearest = enemy
			near_distance = distance
		offset.y = 0.0
		var score := distance
		if Dimension.is_2d():
			if offset.dot(Dimension.plane_axis) * facing_direction.dot(Dimension.plane_axis) <= 0.0:
				continue
		else:
			score = forward.angle_to(offset)
			if offset.is_zero_approx() or score > deg_to_rad(35.0):
				continue
		if score < best_score or (is_equal_approx(score, best_score) and distance < best_distance):
			best = enemy
			best_score = score
			best_distance = distance
	return best if best else nearest


func blink_destination(target: Node3D) -> Vector3:
	var away := target.global_position - global_position
	away.y = 0.0
	if Dimension.is_2d():
		var side := signf(away.dot(Dimension.plane_axis))
		away = Dimension.plane_axis * (side if side != 0.0 else 1.0)
	elif away.is_zero_approx():
		away = Vector3.BACK
	away = away.normalized()
	var center := target.global_position
	var hero_shape := ($CollisionShape3D as CollisionShape3D).shape as CapsuleShape3D
	var target_shape := (target.get_node(^"CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	var clearance := hero_shape.radius + target_shape.radius
	# Detecta também paredes ocas de CSG, mesmo se a cápsula couber inteira do outro lado da face.
	var chest := center + Vector3.UP * hero_shape.height * 0.5
	var ray := PhysicsRayQueryParameters3D.create(chest, chest + away * blink_gap, collision_mask)
	var wall := get_world_3d().direct_space_state.intersect_ray(ray)
	var gap := blink_gap
	if not wall.is_empty():
		var contact: Vector3 = wall.position
		gap = minf(gap, chest.distance_to(contact) - hero_shape.radius - safe_margin)
	if gap < clearance:
		return Vector3.INF
	return TeleportSpace.destination(self, center + away * gap, center + away * clearance)


func blink_behind(target: Node3D) -> bool:
	var spot := blink_destination(target)
	if not spot.is_finite():
		return false
	dashed.emit()
	TeleportSpace.move(self, spot)
	face_target(target)
	dash_ended.emit()
	return true


func face_target(target: Node3D) -> void:
	var look := target.global_position - global_position
	look.y = 0.0
	if not look.is_zero_approx():
		_face(look, 0.0)


func protect_after_blink(duration: float) -> void:
	_prescience_left = maxf(_prescience_left, duration)


# O combo pronto usa seu destino automático, sem abrir a mira entre os chutes.
func teleport_target(body: Node3D) -> void:
	var target := body as CharacterBody3D
	if not target:
		return
	var goal := global_position + _constrain_velocity(facing_direction).normalized() * teleport_distance
	goal.y = global_position.y + teleport_height
	var spot := TeleportSpace.destination(target, goal, target.global_position)
	if spot.is_finite():
		dashed.emit()
		TeleportSpace.move(target, spot)
		dash_ended.emit()
		if target is EnemyGrunt:
			(target as EnemyGrunt).stun(0.6)


# Segurar o golpe equivale a apertar de novo assim que o combo permite.
func _hold_to_combo(delta: float) -> void:
	var mouse_free := Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and Input.get_mouse_button_mask() != 0
	for action: StringName in [&"attack_light", &"attack_heavy"]:
		if not hold_to_combo or mouse_free or not Input.is_action_pressed(action):
			_attack_hold[action] = 0.0
			_hold_blocked.erase(action)
			continue
		if _hold_blocked.has(action):
			continue
		_attack_hold[action] = _attack_hold.get(action, 0.0) + delta
		if _attack_hold[action] >= hold_combo_delay and StringName(_attacks.get(&"_buffered_action")) == &"":
			_attacks.buffer_input(action)


func _unhandled_input(event: InputEvent) -> void:
	if paste_aim != null or health.is_dead() or _hitstun_left > 0.0:
		return
	if event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	for action: StringName in [&"attack_light", &"attack_heavy"]:
		if event.is_action_pressed(action):
			_attacks.buffer_input(action)
			return
	if selecting_edit and event is InputEventKey and event.pressed and not event.is_echo():
		# Na roda, 1–4 põe o poder apontado naquele atalho.
		var quick := (event as InputEventKey).physical_keycode - KEY_1
		if quick >= 0 and quick < EditCaster.QUICK_COUNT:
			edits.assign_quick(quick, edits.selected)
			edit_selector.emit(true, edits.selected)
			get_viewport().set_input_as_handled()
			return
	if selecting_dimension and event is InputEventKey and event.pressed:
		var number := (event as InputEventKey).physical_keycode - KEY_1
		if number >= 0 and number < Dimension.layer_count():
			_set_selector_choice(number)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.is_echo() and not selecting_edit:
		var quick := (event as InputEventKey).physical_keycode - KEY_1
		if quick >= 0 and quick < EditCaster.QUICK_COUNT:
			_quick_pending = quick
			_quick_pending_left = QUICK_BUFFER
			get_viewport().set_input_as_handled()
			return
	if _attacks.is_attacking():
		for action: StringName in [&"dash", &"jump"]:
			if event.is_action_pressed(action):
				_attacks.buffer_input(action)
				return


# Presciência (GDD 4.1): decide se o golpe conecta. Dash recém-iniciado = desvio
# perfeito; segurando Ctrl = desvio automático; senão, acerta.
func _can_receive_hit(hit: HitData) -> bool:
	if health.is_dead() or wall_mode:
		return false
	if _prescience_left > 0.0:
		# Ainda no embalo do desvio: quem ataca agora também erra.
		attack_dodged.emit(hit.attacker, _last_dodge_perfect)
		return false
	if paper_mode and not _is_awake_exiled(hit.attacker):
		return false
	var rules := Trust.rules
	if is_invulnerable:
		if _clock - _dash_started_at <= rules.perfect_dodge_window:
			_prescience_dodge(hit, true)
		return false
	# Esquiva automática só enquanto o jogador segura a Presciência (Ctrl).
	if Input.is_action_pressed("prescience") and Trust.get_tier() >= rules.prescience_min_tier:
		_prescience_dodge(hit, false)
		return false
	return true


func _is_awake_exiled(attacker: Node) -> bool:
	if not is_instance_valid(attacker):
		return false
	var lock := attacker.get_node_or_null(^"PlaneLock") as PlaneLock
	return lock != null and lock.awake and lock.is_drawn()


func _prescience_dodge(hit: HitData, perfect: bool) -> void:
	var rules := Trust.rules
	_prescience_left = rules.prescience_invulnerability
	dodged_attacker.emit(hit.attacker)
	_last_dodge_perfect = perfect
	attack_dodged.emit(hit.attacker, perfect)
	if perfect:
		_spawn_afterimage()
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
	# Só o desvio perfeito congela a tela: num bando os desvios comuns vêm em rajada, e
	# um hitstop a cada um deixava o jogo travando o tempo todo.
	if perfect:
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
	if paste_aim != null:
		paste_aim.cancel()
	_hurtbox.layer = new_layer
	if new_layer != 0:
		_last_2d_layer = new_layer
		_set_paper(false)


# Modo parede. Entra quando o herói, em modo Desenho, anda contra uma parede vertical.
# Lá dentro: esquerda/direita seguem a parede, frente/trás sobem e descem, sem gravidade.
# Sai com pulo, ao desligar o modo Desenho, ou quando a parede acaba (subindo, ele sai
# em cima dela). Devolve true enquanto o movimento do frame foi o da parede.
func _update_wall(delta: float) -> bool:
	if not paper_mode or Dimension.is_2d():
		if wall_mode:
			_leave_wall(Vector3.ZERO)
		return false
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if not wall_mode:
		# Andando contra uma parede vertical? O teste de movimento não mexe no herói.
		var direction := get_move_direction()
		if direction.is_zero_approx():
			return false
		var ahead := move_and_collide(direction * 0.3, true)
		if not ahead or absf(ahead.get_normal().y) > 0.3 or direction.dot(-ahead.get_normal()) < 0.5:
			return false
		# Só entra em parede de verdade: caixa, mureta ou cerca mais baixa que o peito não conta
		# (o herói ficava preso "dentro" delas).
		var chest := global_position + Vector3.UP * 1.5
		var probe := PhysicsRayQueryParameters3D.create(chest, chest - ahead.get_normal() * 1.2, collision_mask)
		probe.exclude = [get_rid()]
		if get_world_3d().direct_space_state.intersect_ray(probe).is_empty():
			return false
		wall_mode = true
		wall_normal = ahead.get_normal()
		# Na entrada a subida começa parada e acelera: sem tranco para cima.
		_wall_time = 0.0
		_attacks.cancel()
		wall_changed.emit(true)
	if Input.is_action_just_pressed("jump"):
		_leave_wall(wall_normal * 6.0 + Vector3.UP * stats.jump_speed)
		return false
	var tangent := Vector3.UP.cross(wall_normal).normalized()
	if tangent.dot(_rig.global_basis.x) < 0.0:
		tangent = -tangent
	_wall_time += delta
	var climb := -input.y * smoothstep(0.1, 0.5, _wall_time)
	velocity = tangent * input.x * wall_speed + Vector3.UP * climb * wall_speed
	move_and_slide()
	# Travou subindo (borda ou marquise no topo): passa por cima e pisa no topo.
	if input.y < -0.3 and _wall_time > 0.1 and get_real_velocity().y < wall_speed * 0.1 and _mantle():
		_leave_wall(Vector3.ZERO)
		return false
	# Continua encostado? Cola de volta na superfície e acompanha a curva da parede.
	var contact := move_and_collide(-wall_normal * 0.5, true)
	if contact and absf(contact.get_normal().y) < 0.3:
		global_position += contact.get_travel()
		wall_normal = contact.get_normal()
	else:
		if input.y < -0.3:
			# Chegou no topo subindo: pisa em cima da parede, sem salto.
			_mantle()
		_leave_wall(Vector3.ZERO)
		return false
	if absf(input.x) > 0.1:
		_face(tangent * signf(input.x), delta)
	return true


# Procura um lugar livre logo acima e para dentro da parede e sobe para ele.
func _mantle() -> bool:
	for rise in [0.6, 1.0, 1.5, 2.0, 2.6]:
		for depth in [0.8, 1.2]:
			var goal: Vector3 = global_position + Vector3.UP * rise - wall_normal * depth
			var spot := TeleportSpace.destination(self, goal, goal)
			if spot.is_finite():
				global_position = TeleportSpace.floor_below(self, spot)
				reset_physics_interpolation()
				return true
	return false


func _leave_wall(push: Vector3) -> void:
	wall_mode = false
	velocity = push
	wall_changed.emit(false)


func _set_paper(active: bool) -> void:
	if active == paper_mode:
		return
	paper_mode = active
	if active:
		var camera := get_viewport().get_camera_3d()
		var away := -camera.global_basis.z if camera else Vector3.FORWARD
		away.y = 0.0
		paper_up = away.normalized() if not away.is_zero_approx() else Vector3.FORWARD
		paper_side = paper_up.cross(Vector3.UP).normalized()
	paper_changed.emit(active)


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
		if tap_snap_paper and Dimension.layer == 0:
			_set_paper(not paper_mode)
			reality_snap.emit(&"paper")
			return -1
		return 0 if Dimension.layer != 0 else _last_2d_layer
	return -1


func _open_selector() -> void:
	selecting_dimension = true
	selector_choice = _last_2d_layer if Dimension.layer == 0 else 0
	_selector_mouse = Vector2.ZERO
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
	# O herói arrasta quem está por perto: a luta continua na dimensão para onde ele foi.
	if shift_pull_radius > 0.0:
		for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
			var lock := enemy.get_node_or_null(^"PlaneLock") as PlaneLock
			var body := enemy as Node3D
			if lock and body and body.global_position.distance_to(global_position) <= shift_pull_radius:
				lock.drag_to(Dimension.layer)


func arm_echo(edit: EchoEdit) -> void:
	_echo = edit
	_echo_left = edit.window if edit.window > 0.0 else INF


## Golpe Eco armado, esperando o próximo golpe acertar.
func is_echo_armed() -> bool:
	return _echo != null and _echo_left > 0.0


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
		hit.layer = target.layer if attack.cuts_dimensions else layer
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
	_pivoting = false
	_flipping = false
	velocity = _constrain_velocity(hit.knockback_world)
	_hitstun_left = hit.hitstun
	_flash_left = 0.08
	_body.material_override = flash_material
	health.damage(hit.damage)


func clear_mark() -> void:
	if is_instance_valid(mark_marker):
		mark_marker.hide()
		mark_marker.queue_free()
	mark_marker = null
	mark_layer = -1


func _exit_tree() -> void:
	clear_mark()


func _on_died() -> void:
	equip_sword(null)
	if paste_aim != null:
		paste_aim.cancel()
	clear_mark()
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
	if sword and not transformed:
		sword_left = maxf(0.0, sword_left - delta)
		if sword_left == 0.0:
			equip_sword(null)
			reality_snap.emit(&"sword_break")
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
	var move_input := get_move_direction().length()
	_move_held = _move_held + delta if move_input >= stats.run_min_input else 0.0
	if is_zero_approx(move_input) or paper_mode:
		_running = false
	if paste_aim != null:
		paste_aim.update_aim()
		# A câmera acompanha o movimento também quando a mira está no plano 2D.
		_move_horizontal(get_move_direction(), is_on_floor(), delta)
		velocity.y -= stats.gravity * delta
		_slide(is_on_floor())
		return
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
	if _update_wall(delta):
		return
	var grounded := is_on_floor()
	var shift_input := shift_target >= 0
	var jump_input := Input.is_action_just_pressed("jump")
	var dash_input := Input.is_action_just_pressed("dash")
	_hold_to_combo(delta)
	_attacks.process_attack(delta, grounded, shift_input or jump_input or dash_input, is_invulnerable)
	if _attacks.just_activated and _attacks.current_attack.cuts_dimensions:
		dimension_cut.emit(_attacks.current_attack)
		reality_snap.emit(&"dimension_cut")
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
	if _read_edit_input() and (free_to_act or _attacks.can_cancel()):
		_cast_reality()
	if _quick_pending >= 0:
		_quick_pending_left -= delta
		if free_to_act or _attacks.can_cancel():
			_cast_quick(_quick_pending)
			_quick_pending = -1
		elif _quick_pending_left <= 0.0:
			_quick_pending = -1
	var direction := Vector3.ZERO if selecting_dimension or selecting_edit else get_move_direction()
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
			_pivoting = false
			_flipping = false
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
			# Com o direcional, o dash emenda na corrida.
			if not paper_mode and not direction.is_zero_approx():
				_running = true
				exit_speed = Vector2(_dash_direction.x, _dash_direction.z) * stats.move_speed
			velocity.x = exit_speed.x
			velocity.z = exit_speed.y
			_cooldown_left = stats.dash_cooldown
			dash_ended.emit()
	if not grounded:
		_coyote_left = maxf(0.0, _coyote_left - delta)
	_buffer_left = maxf(0.0, _buffer_left - delta)


func _slide(grounded: bool) -> void:
	velocity = _constrain_velocity(velocity)
	var fall_speed := maxf(0.0, -velocity.y)
	move_and_slide()
	if Dimension.is_2d():
		global_position = Dimension.project_to_plane(global_position)
	if is_on_floor() and not grounded:
		_attacks.reset_air_route()
		_air_jumps_left = stats.air_jumps
		_air_dash_used = false
		landing_speed = fall_speed
		landed.emit()


func _move_horizontal(direction: Vector3, grounded: bool, delta: float) -> void:
	if _attacks.is_attacking():
		_pivoting = false
		_flipping = false
		if _attack_has_step and (paper_mode or wall_mode):
			_attack_target = null
			_attack_has_step = false
			_attack_step_velocity = Vector3.ZERO
			_attack_heading = direction
		var motion := direction * stats.move_speed * _attacks.get_move_multiplier()
		if _attacks.is_in_startup():
			_turn_for_attack(delta)
		if _attack_has_step:
			if _attacks.is_in_startup():
				motion += _attack_step_velocity
		else:
			_attack_momentum = _attack_momentum.move_toward(Vector3.ZERO, stats.attack_brake * delta)
			motion += _attack_momentum
			var lunge := _attacks.get_lunge_speed()
			if lunge > 0.0:
				motion += facing_direction * maxf(0.0, lunge - _attack_momentum.dot(facing_direction))
		velocity.x = motion.x
		velocity.z = motion.z
		return
	if not paper_mode and not wall_mode:
		# Folga abaixo de run_min_input para o analógico não piscar entre andar e correr.
		if direction.is_zero_approx() or direction.length() < stats.run_min_input * 0.8:
			_running = false
		elif grounded and _move_held >= stats.run_after and direction.length() >= stats.run_min_input:
			_running = true
		var horizontal := Vector3(velocity.x, 0.0, velocity.z)
		if grounded:
			horizontal = _ground_motion(horizontal, direction, delta)
		else:
			# A virada rápida continua no ar: pular junto com a reversão não corta o giro.
			_pivoting = false
			horizontal = _air_motion(horizontal, direction, delta)
		# O corpo segue a velocidade só com o direcional: sem ele (fim do empurrão de um golpe
		# recebido, freada), continua olhando para onde estava.
		var look := direction
		if not _pivoting and not direction.is_zero_approx() and horizontal.length() > stats.face_velocity_speed:
			look = horizontal
		if direction.is_zero_approx():
			_flipping = false
		if not look.is_zero_approx():
			var face_rate := stats.standing_face_rate
			if _pivoting:
				face_rate = stats.pivot_face_rate
			elif _flipping:
				face_rate = stats.reverse_face_rate
			_face(look, delta, face_rate)
			if _flipping and facing_direction.dot(look.normalized()) > 0.98:
				_flipping = false
		velocity.x = horizontal.x
		velocity.z = horizontal.z
		return
	_pivoting = false
	_flipping = false
	var rate := stats.ground_acceleration if grounded else stats.air_acceleration
	if direction.is_zero_approx():
		rate = stats.ground_deceleration if grounded else stats.air_deceleration
	else:
		_face(direction, delta)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * stats.move_speed, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func is_running() -> bool:
	return _running


func is_pivoting() -> bool:
	return _pivoting


func _ground_motion(horizontal: Vector3, direction: Vector3, delta: float) -> Vector3:
	var speed := horizontal.length()
	var heading := horizontal.normalized()
	var brake := stats.run_brake if speed > stats.walk_speed else stats.walk_brake
	if direction.is_zero_approx():
		_pivoting = false
		return heading * move_toward(speed, 0.0, brake * delta)
	var desired := direction.normalized()
	var angle := heading.signed_angle_to(desired, Vector3.UP)
	var reversing := absf(angle) > deg_to_rad(stats.pivot_angle)
	if not stats.pivot_enabled and reversing and speed > stats.steer_start_speed:
		# Sem pivô: a velocidade troca de lado na hora, sem frear, e o corpo vira rápido.
		_flipping = true
		return desired * speed
	if stats.pivot_enabled and speed > stats.pivot_min_speed and reversing:
		_pivoting = true
	elif _pivoting and absf(angle) < deg_to_rad(stats.pivot_cancel_angle):
		# Desistiu da reversão (direcional de volta para a frente): segue sem frear.
		_pivoting = false
	if _pivoting:
		speed = move_toward(speed, 0.0, stats.pivot_brake * delta)
		if speed <= stats.pivot_exit_speed:
			_pivoting = false
			return desired * speed
		return heading * speed
	var target := stats.move_speed if _running else stats.walk_speed * direction.length()
	var run_fraction := clampf(inverse_lerp(stats.walk_speed, stats.move_speed, speed), 0.0, 1.0)
	var accel := stats.walk_acceleration if speed < stats.walk_speed else lerpf(
			stats.run_acceleration, stats.run_top_acceleration, run_fraction)
	if speed < stats.steer_start_speed:
		heading = desired
	elif Dimension.is_2d():
		if heading.dot(desired) < 0.0:
			return heading * move_toward(speed, 0.0, brake * delta)
	else:
		var turn := lerpf(stats.walk_turn_rate, stats.run_turn_rate, run_fraction) * delta
		heading = heading.rotated(Vector3.UP, clampf(angle, -turn, turn))
		if absf(angle) > deg_to_rad(stats.curve_angle) and speed > stats.walk_speed:
			return heading * move_toward(speed, minf(target, stats.walk_speed), stats.curve_brake * delta)
	return heading * move_toward(speed, target, (brake if speed > target else accel) * delta)


## No ar: o direcional guia a velocidade, mas o embalo de um pulo correndo ou de um dash só
## se perde no ritmo do ar (`air_deceleration`), não no da aceleração.
func _air_motion(horizontal: Vector3, direction: Vector3, delta: float) -> Vector3:
	if direction.is_zero_approx():
		return horizontal.move_toward(Vector3.ZERO, stats.air_deceleration * delta)
	var target_speed := stats.move_speed if _running else stats.air_walk_speed
	var speed := horizontal.length()
	if speed > target_speed:
		target_speed = move_toward(speed, target_speed, stats.air_deceleration * delta)
	return horizontal.move_toward(direction * target_speed, stats.air_acceleration * delta)


func equip_sword(data: SwordData) -> void:
	sword_left = data.duration if data else 0.0
	if data == sword:
		return
	if not sword or not data:
		_attacks.cancel()
	_sword = data
	_update_move_set()
	sword_changed.emit(data)


func set_transformed(active: bool) -> void:
	transformed = active
	_update_move_set()


func _update_move_set() -> void:
	if not sword:
		_attacks.move_set = move_set
	elif transformed:
		_attacks.move_set = sword.transformed_move_set
	else:
		_attacks.move_set = sword.move_set


func _attack_offset(enemy: EnemyGrunt) -> Vector3:
	var offset := enemy.global_position - global_position
	offset.y = 0.0
	return _constrain_velocity(offset)


func _attack_gap(attack: AttackData, enemy: EnemyGrunt) -> float:
	var shape := (enemy.get_node(^"CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	var gap := maxf(attack.hitbox_offset.z, stats.attack_min_gap)
	if shape:
		gap += maxf(0.0, shape.radius - GRUNT_CAPSULE_RADIUS)
	return gap


func _choose_attack_target(attack: AttackData, direction: Vector3, startup: float) -> EnemyGrunt:
	if paper_mode or wall_mode or attack.magnet_range <= 0.0:
		return null
	var idle := direction.is_zero_approx()
	var reference := facing_direction if idle else direction.normalized()
	var cone := deg_to_rad(stats.attack_aim_cone_idle if idle else stats.attack_aim_cone)
	var best: EnemyGrunt
	var fallback: EnemyGrunt
	var best_score := INF
	var nearest := stats.attack_aim_behind_range
	var reach := attack.magnet_max_speed * startup + attack.hitbox_size.z * 0.5
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyGrunt
		if not enemy or enemy.health.is_dead() or not enemy.is_visible_in_tree() or not enemy._can_receive_hit():
			continue
		var plane := enemy.get_node(^"PlaneLock") as PlaneLock
		if not plane.is_with_hero() or plane.is_exiled():
			continue
		if absf(enemy.global_position.y - global_position.y) > stats.attack_aim_height:
			continue
		var offset := enemy.global_position - global_position
		offset.y = 0.0
		if offset.length() > minf(attack.magnet_range, _attack_gap(attack, enemy) + reach):
			continue
		offset = _constrain_velocity(offset)
		var distance := offset.length()
		if Dimension.is_2d() and reference.dot(offset) <= 0.0:
			continue
		if idle and distance <= nearest:
			fallback = enemy
			nearest = distance
		var angle := reference.angle_to(offset)
		if angle <= cone:
			var score := distance * (1.0 + angle / maxf(cone, 0.00001))
			if score < best_score:
				best = enemy
				best_score = score
	return best if best else fallback


func _turn_for_attack(delta: float) -> void:
	if is_instance_valid(_attack_target):
		_attack_heading = _attack_offset(_attack_target)
	if not _attack_heading.is_zero_approx():
		if _attack_turn_left <= delta:
			_face(_attack_heading, 0.0)
		else:
			var rate := facing_direction.angle_to(_attack_heading) / _attack_turn_left
			_face(_attack_heading, delta, rate)
	_attack_turn_left = maxf(0.0, _attack_turn_left - delta)


func _on_attack_started(attack: AttackData) -> void:
	var combos := get_node_or_null(^"Combos") as HeroCombos
	var direction := Vector3.ZERO if combos and combos.busy else get_move_direction()
	var startup := attack.startup_frames / AttackRunner.FRAMES_PER_SECOND
	_attack_target = _choose_attack_target(attack, direction, startup)
	_attack_has_step = _attack_target != null
	_attack_heading = direction
	_attack_turn_left = minf(stats.attack_turn_time, 0.6 * startup)
	_attack_momentum = Vector3(velocity.x, 0.0, velocity.z)
	_attack_step_velocity = Vector3.ZERO
	if _attack_has_step:
		_attack_momentum = Vector3.ZERO
		_attack_heading = _attack_offset(_attack_target)
		if startup > 0.0:
			var gap := _attack_gap(attack, _attack_target)
			var speed := clampf((_attack_heading.length() - gap) / startup, 0.0, attack.magnet_max_speed)
			_attack_step_velocity = _attack_heading.normalized() * speed
	if startup == 0.0 or Dimension.is_2d() or is_floor_drawing():
		_attack_turn_left = 0.0
		_turn_for_attack(0.0)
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
	_last_hit_attack = attack.id
	_last_hit_clock = _clock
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


## Desenho no chão: o herói está de perfil, então só olha para um dos dois lados do papel.
func is_floor_drawing() -> bool:
	return paper_mode and not wall_mode and not Dimension.is_2d()


func _face(direction: Vector3, delta: float, max_rate: float = 0.0) -> void:
	if is_floor_drawing():
		var side := direction.dot(paper_side)
		if absf(side) < 0.2:
			side = facing_direction.dot(paper_side)
		direction = paper_side * (1.0 if side >= 0.0 else -1.0)
		delta = 0.0
	var yaw := atan2(-direction.x, -direction.z)
	if Dimension.is_2d() or delta == 0.0:
		var previous_yaw := _facing.rotation.y
		_facing.rotation.y = yaw
		if not is_equal_approx(previous_yaw, yaw):
			_facing.reset_physics_interpolation()
		return
	if max_rate > 0.0:
		_facing.rotation.y = rotate_toward(_facing.rotation.y, yaw, max_rate * delta)
		return
	_facing.rotation.y = lerp_angle(_facing.rotation.y, yaw, 1.0 - exp(-stats.turn_speed * delta))
