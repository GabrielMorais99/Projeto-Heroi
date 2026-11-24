class_name PlayerController
extends CharacterBody3D

signal jumped
signal landed
signal dashed
signal dash_ended

@export var stats: MovementStats
@onready var _visual: Node3D = $Visual
@onready var _rig: CameraRig = $CameraRig

var is_invulnerable: bool:
	get:
		return _dash_left > 0.0

var _dash_left: float = 0.0
var _cooldown_left: float = 0.0
var _dash_direction: Vector3
var _air_dash_used: bool = false
var _air_jumps_left: int
var _coyote_left: float = 0.0
var _buffer_left: float = 0.0


func _ready() -> void:
	_air_jumps_left = stats.air_jumps
	_rig.setup(self, stats)
	dashed.connect(_rig.set_dash_fov.bind(true))
	dash_ended.connect(_rig.set_dash_fov.bind(false))


func get_move_direction() -> Vector3:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	return _rig.global_basis * Vector3(input.x, 0.0, input.y)


func _constrain_velocity(v: Vector3) -> Vector3:
	return v


func _physics_process(delta: float) -> void:
	var grounded := is_on_floor()
	var direction := get_move_direction()
	var jump_pressed := Input.is_action_just_pressed("jump")
	if jump_pressed:
		_buffer_left = stats.jump_buffer_time
	if grounded:
		_coyote_left = stats.coyote_time

	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if Input.is_action_just_pressed("dash") and _dash_left <= 0.0 and _cooldown_left <= 0.0:
		if stats.dash_duration > 0.0 and (grounded or not _air_dash_used):
			_dash_direction = -_visual.global_basis.z if direction.is_zero_approx() else direction.normalized()
			_dash_left = stats.dash_duration
			_air_dash_used = not grounded
			dashed.emit()

	var dashing := _dash_left > 0.0
	if dashing:
		velocity = _dash_direction * stats.dash_speed
		_face(_dash_direction, delta)
	else:
		_move_horizontal(direction, grounded, delta)
		if not grounded:
			var gravity_scale := stats.fall_gravity_multiplier if velocity.y <= 0.0 else 1.0
			velocity.y -= stats.gravity * gravity_scale * delta
		var can_ground_jump := grounded or _coyote_left > 0.0
		var wants_jump := jump_pressed or _buffer_left > 0.0
		if wants_jump and (can_ground_jump or _air_jumps_left > 0):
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

	velocity = _constrain_velocity(velocity)
	move_and_slide()
	if is_on_floor() and not grounded:
		_air_jumps_left = stats.air_jumps
		_air_dash_used = false
		landed.emit()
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


func _move_horizontal(direction: Vector3, grounded: bool, delta: float) -> void:
	var rate := stats.ground_acceleration if grounded else stats.air_acceleration
	if direction.is_zero_approx():
		rate = stats.ground_deceleration if grounded else stats.air_deceleration
	else:
		_face(direction, delta)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(direction * stats.move_speed, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func _face(direction: Vector3, delta: float) -> void:
	var yaw := atan2(-direction.x, -direction.z)
	_visual.rotation.y = lerp_angle(_visual.rotation.y, yaw, 1.0 - exp(-stats.turn_speed * delta))
