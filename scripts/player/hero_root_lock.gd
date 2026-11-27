class_name HeroRootLock
extends SkeletonModifier3D
## Mantém o quadril sobre o corpo de colisão. Algumas animações trazem deslocamento
## horizontal no quadril (o personagem "anda" dentro da própria animação); no jogo quem
## move o herói é o PlayerController, então aqui só a altura da animação é mantida.

@export var bone_name: StringName = &"Hips"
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
	var pose := skeleton.get_bone_pose_position(bone)
	var offset := Vector2(pose.x - rest.x, pose.z - rest.z).limit_length(max_offset)
	skeleton.set_bone_pose_position(bone, Vector3(rest.x + offset.x, pose.y, rest.z + offset.y))
