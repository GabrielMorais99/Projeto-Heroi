class_name HeroBoneOffset
extends SkeletonModifier3D
## Correção fixa somada à pose de alguns ossos, em qualquer animação. Os ângulos são em
## graus, nos eixos globais da pose de repouso (T-pose: braços em X, palmas em -Y).
## Usada para desvirar as mãos: as animações convertidas chegam com a palma para a frente.

@export var offsets: Dictionary[StringName, Vector3] = {}


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if not skeleton:
		return
	for bone_name: StringName in offsets:
		var bone := skeleton.find_bone(bone_name)
		if bone < 0:
			continue
		var turn := Quaternion.from_euler(offsets[bone_name] * (PI / 180.0))
		var rest_global := skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
		var pose := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone, pose * rest_global.inverse() * turn * rest_global)
