class_name PlayerController
extends CharacterBody3D

signal jumped
signal landed
signal dashed
signal dash_ended
signal attack_hit(attack: AttackData, target: Hurtbox)
signal combo_changed(count: int)

@export var flash_material: Material
@export var stats: MovementStats
@export var move_set: MoveSet
@onready var health: Health = $Health
@onready var _hurtbox: Hurtbox = $Hurtbox
@onready var _visual: Node3D = $Visual
@onready var _body: MeshInstance3D = $Visual/Body
@onready var _rig: CameraRig = $CameraRig
@onready var _attacks: AttackRunner = $AttackRunner

var combo_count: int = 0
var damage_multiplier: float = 1.0
var current_attack_has_hit: bool = false

var is_invulnerable: bool:
	get:
		return _dash_left > 0.0

var facing_direction: Vector3:
	get:
		return -_visual.global_basis.z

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
	if _attacks.is_attacking():
		for action: StringName in [&"dimension_shift", &"dash", &"jump"]:
			if event.is_action_pressed(action):
				_attacks.buffer_input(action)
				return


func _can_receive_hit() -> bool:
	return not is_invulnerable and not health.is_dead()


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
	hide()
	await get_tree().create_timer(1.0).timeout
	global_position = _spawn
	reset_physics_interpolation()
	if Dimension.is_2d():
		Dimension.force_mode(Dimension.Mode.THREE_D)
	velocity = Vector3.ZERO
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
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if _hitstun_left > 0.0:
		_hitstun_left = maxf(0.0, _hitstun_left - delta)
		velocity.y -= stats.gravity * delta
		var was_grounded := is_on_floor()
		_slide(was_grounded)
		return
	var grounded := is_on_floor()
	var shift_input := Input.is_action_just_pressed("dimension_shift")
	var jump_input := Input.is_action_just_pressed("jump")
	var dash_input := Input.is_action_just_pressed("dash")
	_attacks.process_attack(delta, grounded, shift_input or jump_input or dash_input, is_invulnerable)
	var cancel_action := _attacks.cancel_action
	var free_to_act := not _attacks.is_attacking()
	if cancel_action == &"dimension_shift" or (free_to_act and shift_input):
		if Dimension.request_shift(global_position, _rig.global_basis.x):
			_attacks.consume_cancel(&"dimension_shift")
	var direction := get_move_direction()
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
	damage_multiplier = Trust.rules.damage_by_tier[tier]
	_attacks.damage_multiplier = damage_multiplier


func _face(direction: Vector3, delta: float) -> void:
	var yaw := atan2(-direction.x, -direction.z)
	if Dimension.is_2d() or delta == 0.0:
		var previous_yaw := _visual.rotation.y
		_visual.rotation.y = yaw
		if not is_equal_approx(previous_yaw, yaw):
			_visual.reset_physics_interpolation()
		return
	_visual.rotation.y = lerp_angle(_visual.rotation.y, yaw, 1.0 - exp(-stats.turn_speed * delta))
