class_name HeroRootLock
extends SkeletonModifier3D
## Mantém o quadril sobre o corpo de colisão. Algumas animações trazem deslocamento
## horizontal no quadril (o personagem "anda" dentro da própria animação); no jogo quem
## move o herói é o PlayerController, então aqui só a altura da animação é mantida.
##
## Também tira os pés de dentro do chão. As animações convertidas trazem o quadril baixo
## para as pernas deste modelo, e o pé afundava de 7 a 10 cm parado ou andando. No
## repouso (T-pose) a sola do modelo fica em y = 0, então nenhum osso do pé pode ficar
## abaixo da própria altura de repouso: o quadril sobe o que faltar. Só com o corpo no
## chão e de pé (no ar não há chão para atravessar; no Modo Desenho o esqueleto está
## deitado ou na parede), e a subida entra e sai aos poucos para não dar tranco.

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
## Quão rápido a subida entra ao pousar e sai ao descer ou sair do chão (m/s, no espaço
## do esqueleto): 10 cm em 0,07 s. Depois de assentado no chão ela sobe na hora, para o
## pé da corrida não afundar.
@export var lift_speed: float = 1.5
## Quanto tempo no chão até a subida passar a acompanhar o pé na hora (s).
@export var settle_time: float = 0.12

var _lift: float = 0.0
var _grounded_for: float = 0.0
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
	var standing := _standing()
	_grounded_for = _grounded_for + delta if standing else 0.0
	var target := _ground_lift(skeleton) if standing else 0.0
	if target > _lift and _grounded_for >= settle_time:
		_lift = target
	else:
		_lift = move_toward(_lift, target, lift_speed * delta)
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
	if _body.get(&"paper_mode") or _body.get(&"wall_mode"):
		return false
	return _body.is_on_floor()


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
