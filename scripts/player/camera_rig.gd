class_name CameraRig
extends Node3D

@onready var _arm: SpringArm3D = $SpringArm3D
@onready var _camera: Camera3D = $SpringArm3D/Camera3D

var _target: CharacterBody3D
var _stats: MovementStats
var _fov_tween: Tween


func setup(target: CharacterBody3D, stats: MovementStats) -> void:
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
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	global_position = global_position.lerp(_focus_position(), 1.0 - exp(-_stats.follow_speed * delta))
	var stick := Input.get_vector("cam_left", "cam_right", "cam_up", "cam_down")
	_orbit(stick * _stats.stick_speed * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_orbit(event.screen_relative * _stats.mouse_sensitivity)


func set_dash_fov(active: bool) -> void:
	if _fov_tween:
		_fov_tween.kill()
	_fov_tween = create_tween()
	_fov_tween.tween_property(_camera, "fov", _stats.dash_fov if active else _stats.normal_fov,
			_stats.fov_blend_time).set_trans(Tween.TRANS_SINE)


func _focus_position() -> Vector3:
	return _target.get_global_transform_interpolated().origin + Vector3.UP * _stats.camera_height


func _orbit(look: Vector2) -> void:
	rotation.y -= look.x
	_arm.rotation.x = clampf(_arm.rotation.x - look.y,
			deg_to_rad(_stats.min_pitch_degrees), deg_to_rad(_stats.max_pitch_degrees))
