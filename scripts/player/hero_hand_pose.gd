class_name HeroHandPose
extends SkeletonModifier3D
## Gesto aplicado por cima da animação (estalo de dedos, girar a ficha, inclinar o tronco).
## `influence` (do SkeletonModifier3D) mistura com a animação; `blend` vai da pose A (0)
## à pose B (1). Os ângulos são em graus, nos eixos globais da pose de repouso do braço
## direito (T-pose: braço em -X, palma em -Y), relativos ao osso pai. As chaves não têm
## o lado ("UpperArm", "MiddleProximal"); `left` espelha o gesto no braço esquerdo.

@export_range(0.0, 1.0) var blend: float = 0.0
@export var left: bool = false
@export var pose_a: Dictionary[StringName, Vector3] = {}
## Só os ossos que mudam entre A e B.
@export var pose_b: Dictionary[StringName, Vector3] = {}


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if not skeleton:
		return
	var side := "Left" if left else "Right"
	for key: StringName in pose_a:
		var bone := skeleton.find_bone(side + key)
		if bone < 0:
			bone = skeleton.find_bone(key)  # ossos sem lado (coluna, pescoço, cabeça)
		if bone < 0:
			continue
		var turn := _turn(pose_a[key])
		if pose_b.has(key):
			turn = turn.slerp(_turn(pose_b[key]), blend)
		var rest_global := skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
		var rest_local := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		skeleton.set_bone_pose_rotation(bone, rest_local * rest_global.inverse() * turn * rest_global)


func _turn(degrees: Vector3) -> Quaternion:
	if left:
		degrees = Vector3(degrees.x, -degrees.y, -degrees.z)
	return Quaternion.from_euler(degrees * (PI / 180.0))
