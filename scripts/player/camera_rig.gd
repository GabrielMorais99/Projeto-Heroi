class_name CameraRig
extends Node3D

@onready var _arm: SpringArm3D = $SpringArm3D
@onready var _camera: Camera3D = $SpringArm3D/Camera3D

var _target: PlayerController
var _stats: MovementStats
var _fov_tween: Tween
var _arena_yaw: float
var _arena_pitch: float
var _arena_length: float
var _arena_camera_z: float
var _arena_near: float
var _arena_mask: int
var _shake_strength: float = 0.0
@export var shake_frequency: float = 16.0
var _shake_direction: Vector2
var _shake_first_frame: bool
var _shake_directed: bool
var _shake_duration: float
var _shake_end_usec: int


func setup(target: PlayerController, stats: MovementStats) -> void:
	_target = target
	_stats = stats
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_position = _focus_position()
	global_rotation = Vector3.ZERO
	_arm.rotation.x = deg_to_rad(stats.initial_pitch_degrees)
	_arm.spring_length = stats.camera_distance
	_arm.add_excluded_object(target.get_rid())
	_camera.fov = stats.normal_fov
	Dimension.dimension_changed.connect(_on_dimension_changed)
	if Dimension.is_2d():
		_on_dimension_changed(Dimension.mode)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func shake(strength: float, duration: float, direction: Vector3 = Vector3.ZERO) -> void:
	if strength <= 0.0 or duration <= 0.0:
		return
	var now := Time.get_ticks_usec()
	_shake_strength = maxf(strength, _remaining_shake(now))
	_shake_directed = not direction.is_zero_approx()
	_shake_first_frame = _shake_directed
	if _shake_directed:
		var basis := _camera.global_basis.orthonormalized()
		_shake_direction = Vector2(direction.dot(basis.x), direction.dot(basis.y)).normalized()
		_camera.h_offset = _shake_direction.x * _shake_strength
		_camera.v_offset = _shake_direction.y * _shake_strength
	_shake_duration = duration
	_shake_end_usec = now + roundi(duration * 1_000_000)


func _remaining_shake(now: int) -> float:
	if now >= _shake_end_usec:
		return 0.0
	return _shake_strength * (_shake_end_usec - now) / (1_000_000.0 * _shake_duration)


func _process(delta: float) -> void:
	if _shake_strength > 0.0:
		var now := Time.get_ticks_usec()
		var radius := _remaining_shake(now)
		var offset: Vector2
		if _shake_first_frame and radius > 0.0:
			offset = _shake_direction * _shake_strength
			_shake_first_frame = false
		elif _shake_directed:
			var elapsed := _shake_duration - (_shake_end_usec - now) / 1_000_000.0
			offset = _shake_direction * radius * cos(TAU * shake_frequency * elapsed)
		else:
			offset = Vector2.RIGHT.rotated(randf() * TAU) * radius
		_camera.h_offset = offset.x
		_camera.v_offset = offset.y
		if radius == 0.0:
			_shake_strength = 0.0
	var speed := Dimension.stats.follow_speed_2d if Dimension.is_2d() else _stats.follow_speed
	global_position = global_position.lerp(_focus_position(), 1.0 - exp(-speed * delta))
	if Dimension.is_2d():
		return
	var stick := Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
	_orbit(stick * _stats.stick_speed * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not Dimension.is_2d():
		_orbit(event.screen_relative * _stats.mouse_sensitivity)


func set_dash_fov(active: bool) -> void:
	if Dimension.is_2d():
		return
	if _fov_tween:
		_fov_tween.kill()
	_fov_tween = create_tween()
	_fov_tween.tween_property(_camera, "fov", _stats.dash_fov if active else _stats.normal_fov,
			_stats.fov_blend_time).set_trans(Tween.TRANS_SINE)


func _focus_position() -> Vector3:
	var pos := _target.get_global_transform_interpolated().origin
	if Dimension.is_2d():
		var ahead := Dimension.plane_axis * _target.facing_direction.dot(Dimension.plane_axis)
		return (Dimension.project_to_plane(pos) + Vector3.UP * Dimension.stats.camera_height_2d
				+ ahead * Dimension.stats.camera_lead_2d)
	return pos + Vector3.UP * _stats.camera_height


func _on_dimension_changed(new_mode: Dimension.Mode) -> void:
	if new_mode == Dimension.Mode.TWO_D:
		_arena_yaw = rotation.y
		_arena_pitch = _arm.rotation.x
		_arena_length = _arm.spring_length
		_arena_camera_z = _camera.position.z
		_arena_near = _camera.near
		_arena_mask = _arm.collision_mask
		if _fov_tween:
			_fov_tween.kill()
		var axis := Dimension.plane_axis
		rotation.y = atan2(-axis.z, axis.x)
		_arm.rotation.x = deg_to_rad(Dimension.stats.camera_pitch_2d_degrees)
		_arm.collision_mask = 0
		_arm.spring_length = Dimension.stats.camera_distance_2d
		# O braço atualiza os filhos no tick de física seguinte ao estalo.
		_camera.position.z = _arm.spring_length
		_camera.set_orthogonal(Dimension.stats.ortho_size,
				_arm.spring_length - Dimension.stats.foreground_clip, _camera.far)
	else:
		rotation.y = _arena_yaw
		_arm.rotation.x = _arena_pitch
		_arm.spring_length = _arena_length
		_arm.collision_mask = _arena_mask
		_camera.position.z = _arena_camera_z
		_camera.set_perspective(_stats.normal_fov, _arena_near, _camera.far)
	global_position = _focus_position()


func _orbit(look: Vector2) -> void:
	rotation.y -= look.x
	_arm.rotation.x = clampf(_arm.rotation.x - look.y,
			deg_to_rad(_stats.min_pitch_degrees), deg_to_rad(_stats.max_pitch_degrees))
