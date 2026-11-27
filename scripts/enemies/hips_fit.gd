class_name HipsFit
extends SkeletonModifier3D
## Ajusta o quadril de um corpo às animações feitas para outro (tarefa 017). As animações
## trazem a posição do quadril em metros do corpo original; aqui ela é reescalada para a
## altura deste esqueleto (senão ele flutua ou afunda) e o deslocamento horizontal é
## limitado, porque quem move o inimigo é a física, não a animação.

@export var bone_name: StringName = &"Hips"
## Altura (m) do quadril em repouso no corpo para o qual as animações foram feitas.
@export var source_height: float = 0.921
## Quanto o quadril pode sair do centro (m): o bastante para transferir o peso.
@export var max_offset: float = 0.2


func _process_modification() -> void:
	var skeleton := get_skeleton()
	if not skeleton:
		return
	var bone := skeleton.find_bone(bone_name)
	if bone < 0:
		return
	var rest := skeleton.get_bone_rest(bone).origin
	var ratio := rest.y / source_height if source_height > 0.0 else 1.0
	var pose := skeleton.get_bone_pose_position(bone) * ratio
	var offset := Vector2(pose.x - rest.x, pose.z - rest.z).limit_length(max_offset)
	skeleton.set_bone_pose_position(bone, Vector3(rest.x + offset.x, pose.y, rest.z + offset.y))
