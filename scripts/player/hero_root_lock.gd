class_name HeroRootLock
extends SkeletonModifier3D
## Mantém o quadril sobre o corpo de colisão. Algumas animações trazem deslocamento
## horizontal no quadril (o personagem "anda" dentro da própria animação); no jogo quem
## move o herói é o PlayerController, então aqui só a altura da animação é mantida.
##
## Também tira os pés de dentro do chão. As animações convertidas trazem o quadril baixo
## para as pernas deste modelo, e o pé afundava de 7 a 10 cm parado ou andando. No
## repouso (T-pose) a sola do modelo fica em y = 0, então nenhum osso do pé pode ficar
## abaixo da própria altura de repouso: o quadril sobe o que faltar. A medida só vale com o
## corpo no chão e de pé. No ar a subida fica a do último apoio: o quadril baixo vem da
## conversão e vale para todas as animações, então o pulo não afunda o corpo na saída nem
## põe o pé dentro do chão no pouso. No Modo Desenho (esqueleto deitado ou na parede) ela
## sai aos poucos.

@export var bone_name: StringName = &"Hips"
## Quanto o quadril pode sair do centro (m): o bastante para transferir o peso.
@export var max_offset: float = 0.2
## Ossos que encostam no chão (o tornozelo e a base dos dedos de cada pé).
@export var foot_bones: Array[StringName] = [&"LeftFoot", &"RightFoot", &"LeftToes", &"RightToes"]
## Folga da sola acima do chão de colisão (m, no mundo): o chão pintado da cidade fica
## 2 cm acima dele.
@export var ground_clearance: float = 0.02
## Maior subida do quadril (m, no espaço do esqueleto).
@export var max_lift: float = 0.2
## No chão a subida acompanha o pé mais baixo na hora; quando ele sobe, ela desce a esta
## velocidade (m/s, no espaço do esqueleto), e também sai a ela no Modo Desenho.
@export var lift_speed: float = 1.5

var _lift: float = 0.0
var _body: CharacterBody3D


func _ready() -> void:
	var node := get_parent()
	while node and not node is CharacterBody3D:
		node = node.get_parent()
	_body = node as CharacterBody3D


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if not skeleton:
		return
	var bone := skeleton.find_bone(bone_name)
	if bone < 0:
		return
	var rest := skeleton.get_bone_rest(bone).origin
	var pose := skeleton.get_bone_pose_position(bone)
	var offset := Vector2(pose.x - rest.x, pose.z - rest.z).limit_length(max_offset)
	var position := Vector3(rest.x + offset.x, pose.y, rest.z + offset.y)
	delta = maxf(delta, 0.0)
	if _drawing():
		_lift = move_toward(_lift, 0.0, lift_speed * delta)
	elif _standing():
		var target := _ground_lift(skeleton)
		_lift = target if target > _lift else move_toward(_lift, target, lift_speed * delta)
	var lift := _lift
	if lift > 0.0:
		# A subida é vertical no espaço do esqueleto; o quadril se move no espaço do pai.
		var parent := skeleton.get_bone_parent(bone)
		var up := Vector3.UP * lift
		if parent >= 0:
			up = skeleton.get_bone_global_pose(parent).basis.inverse() * up
		position += up
	skeleton.set_bone_pose_position(bone, position)


## De pé no chão: sem corpo (modelo solto) vale sempre; no ar ou no Modo Desenho, não.
func _standing() -> bool:
	if not is_instance_valid(_body):
		return true
	return not _drawing() and _body.is_on_floor()


## Modo Desenho: o esqueleto está deitado no chão ou na parede.
func _drawing() -> bool:
	return is_instance_valid(_body) and bool(_body.get(&"paper_mode") or _body.get(&"wall_mode"))


## Quanto o pé mais baixo está abaixo do chão (mais a folga), no espaço do esqueleto.
func _ground_lift(skeleton: Skeleton3D) -> float:
	var scale_y := absf(skeleton.global_basis.get_scale().y)
	var clearance := ground_clearance / scale_y if scale_y > 0.0 else 0.0
	var lift := 0.0
	for foot: StringName in foot_bones:
		var index := skeleton.find_bone(foot)
		if index < 0:
			continue
		var below := skeleton.get_bone_global_rest(index).origin.y + clearance \
				- skeleton.get_bone_global_pose(index).origin.y
		lift = maxf(lift, below)
	return minf(lift, max_lift)
