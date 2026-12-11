class_name EnemyFlinch
extends SkeletonModifier3D

@export var weights: Dictionary[StringName, float] = {
	&"Hips": 0.1, &"Spine": 0.25, &"Chest": 0.25,
	&"UpperChest": 0.2, &"Neck": 0.1, &"Head": 0.1,
}
@export var light_angle: float = 14.0
@export var heavy_angle: float = 28.0
@export var max_angle: float = 38.0
@export var twist_angle: float = 6.0
@export var frequency: float = 16.0
@export_range(0.0, 0.99) var damping: float = 0.45
@export var settle_angle: float = 0.05

var paused: bool = false
var _axis_world: Vector3
var _angle: float
var _velocity: float
var _twist_ratio: float
var _side: float = -1.0


func impulse(direction_world: Vector3, strength: float) -> void:
	var axis := Vector3.UP.cross(direction_world).normalized()
	if axis.is_zero_approx():
		return
	_axis_world = axis
	_angle = minf(deg_to_rad(max_angle), _angle + deg_to_rad(lerpf(light_angle, heavy_angle, strength)))
	_velocity = 0.0
	_side = -_side
	_twist_ratio = _side * deg_to_rad(twist_angle) / _angle if _angle > 0.0 else 0.0


func reset_spring() -> void:
	_angle = 0.0
	_velocity = 0.0


func _process_modification_with_delta(delta: float) -> void:
	if _angle == 0.0 and _velocity == 0.0:
		return
	# Solução da mola subamortecida. Durante o hitstop a pose é reaplicada sem avançar.
	if not paused and delta > 0.0 and frequency > 0.0:
		var decay := damping * frequency
		var omega := frequency * sqrt(1.0 - damping * damping)
		var cosine := cos(omega * delta)
		var sine := sin(omega * delta) / omega
		var envelope := exp(-decay * delta)
		var next := envelope * (_angle * cosine + (_velocity + decay * _angle) * sine)
		_velocity = envelope * (_velocity * cosine - (frequency * frequency * _angle + decay * _velocity) * sine)
		_angle = next
		if maxf(absf(_angle), absf(_velocity) / frequency) < deg_to_rad(settle_angle):
			reset_spring()
			return
	var skeleton := get_skeleton()
	var basis := skeleton.global_basis
	if is_zero_approx(basis.determinant()):
		return
	var to_skeleton := basis.orthonormalized().inverse()
	for bone_name: StringName in weights:
		var bone := skeleton.find_bone(bone_name)
		if bone < 0:
			continue
		var weight := weights[bone_name]
		var local_axes := skeleton.get_bone_global_pose(bone).basis.orthonormalized().inverse() * to_skeleton
		var bend := Quaternion((local_axes * _axis_world).normalized(), _angle * weight)
		var twist := Quaternion((local_axes * Vector3.UP).normalized(), _angle * weight * _twist_ratio)
		skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone) * bend * twist)
