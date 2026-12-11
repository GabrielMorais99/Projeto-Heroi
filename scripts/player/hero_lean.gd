class_name HeroLean
extends SkeletonModifier3D
## Peso no corpo, só visual: as hitboxes seguem o nó Visual e aqui só os ossos mudam.
## - Curva (só correndo): o corpo deita para dentro, quadril e coluna juntos, girando em
##   volta da linha dos pés; o quadril acerta a altura para o pé mais baixo não sair do lugar.
## - Arranque e freada: o tronco (Spine e Chest) inclina para onde o corpo acelera: para
##   a frente no arranque, para trás na freada e no pivô (contra a velocidade antiga).
## - Pouso andando: o quadril afunda e volta numa mola, e os joelhos dobram para os pés
##   ficarem onde a animação os pôs.
## Fica depois do RootLock (que já tirou os pés de dentro do chão) e antes das poses de
## mão. O HeroVisual liga e desliga com `engaged`; desligado, tudo volta a zero aos poucos.

## Curva: inclinação (rad) = giro da velocidade (rad/s) × velocidade (m/s) × ganho.
@export var roll_gain: float = 0.02
@export var max_roll_degrees: float = 14.0
@export var roll_smoothing: float = 10.0
## Giro mais rápido que isto (rad/s) é salto de direção (fim do pivô, saída do parado),
## não curva. Abaixo de `min_turn_speed` (m/s) não há curva para inclinar.
@export var max_turn_rate: float = 14.0
@export var min_turn_speed: float = 0.5
## A inclinação de curva só aparece correndo: nada até `lean_start_speed` (m/s) e inteira a
## partir de `lean_full_speed`. Andando, cada troca de direção dava um tranco de 10°.
@export var lean_start_speed: float = 3.0
@export var lean_full_speed: float = 6.0
## Arranque e freada: graus por m/s² de aceleração no sentido do movimento, com limites.
@export var pitch_per_acceleration: float = 0.4
@export var max_forward_degrees: float = 6.0
@export var max_back_degrees: float = 10.0
@export var pitch_smoothing: float = 8.0
## Parte da inclinação do tronco que fica na Spine; o resto vai para o Chest.
@export_range(0.0, 1.0) var spine_share: float = 0.5
## Pouso: mola do afundo do quadril, frequência (rad/s) e amortecimento (1 = sem quicar).
@export var dip_frequency: float = 18.0
@export var dip_damping: float = 1.0
## Desligado, o afundo que sobrou sai a esta velocidade (m/s).
@export var dip_release_speed: float = 0.5
## Folga da sola acima do chão (m, no mundo), a mesma do RootLock.
@export var ground_clearance: float = 0.02
@export var hips_bone: StringName = &"Hips"
@export var spine_bone: StringName = &"Spine"
@export var chest_bone: StringName = &"Chest"
@export var foot_bones: Array[StringName] = [&"LeftFoot", &"RightFoot", &"LeftToes", &"RightToes"]

## Ligado pelo HeroVisual: de pé no chão, no 3D, fora do Modo Desenho e sem golpe ou gesto.
var engaged: bool = false
## Inclinações aplicadas agora (rad): roll > 0 deita para a esquerda; pitch > 0 tronco
## para a frente; side > 0 tronco para a esquerda (no pivô, com o corpo de lado).
var roll: float = 0.0
var pitch: float = 0.0
var side: float = 0.0
## Afundo do quadril aplicado agora (m, no mundo).
var dip: float = 0.0

var _player: PlayerController
var _dip_speed: float = 0.0
var _roll_target: float = 0.0
var _pitch_target: float = 0.0
var _side_target: float = 0.0
var _measured: bool = false
var _was_dashing: bool = false
var _last_speed: float = 0.0
var _last_heading: Vector3
var _resolved: bool = false
var _bones_ok: bool = false
var _hips: int = -1
var _spine: int = -1
var _chest: int = -1
var _feet: PackedInt32Array = []
## Pernas: [coxa, canela, pé] de cada lado.
var _legs: Array[PackedInt32Array] = []
## Frente e esquerda do corpo no espaço do esqueleto (o modelo olha para +Z).
var _forward: Vector3 = Vector3.BACK
var _left: Vector3 = Vector3.RIGHT


func _ready() -> void:
	var node := get_parent()
	while node and not node is CharacterBody3D:
		node = node.get_parent()
	_player = node as PlayerController


## Pouso andando: o quadril afunda cerca de `depth` metros e volta na mola.
func land(depth: float) -> void:
	if depth <= 0.0:
		return
	# Mola a partir do repouso: com amortecimento 1, o pico do afundo é v0 / (ω e).
	_dip_speed += depth * dip_frequency * exp(1.0)


# A velocidade muda nos passos da física: a curva e a aceleração são medidas aqui.
func _physics_process(delta: float) -> void:
	if not _player or delta <= 0.0:
		return
	var velocity := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var speed := velocity.length()
	var heading := velocity / speed if speed > 0.001 else Vector3.ZERO
	var dashing := _player.is_invulnerable
	var turn := 0.0
	var acceleration := 0.0
	# O dash e a saída dele são saltos de velocidade, não arranque nem freada.
	if _measured and not dashing and not _was_dashing:
		acceleration = (speed - _last_speed) / delta
		if speed > min_turn_speed and _last_speed > min_turn_speed:
			var rate := _last_heading.signed_angle_to(heading, Vector3.UP) / delta
			if absf(rate) <= max_turn_rate:
				turn = rate
	_measured = true
	_was_dashing = dashing
	_last_speed = speed
	_last_heading = heading
	var pivoting := _player.is_pivoting()
	var max_roll := deg_to_rad(max_roll_degrees)
	var running := smoothstep(lean_start_speed, lean_full_speed, speed)
	_roll_target = 0.0 if pivoting else clampf(turn * speed * roll_gain, -max_roll, max_roll) * running
	var forward := _player.facing_direction
	forward.y = 0.0
	forward = forward.normalized() if not forward.is_zero_approx() else Vector3.FORWARD
	var lean := clampf(deg_to_rad(acceleration * pitch_per_acceleration),
			-deg_to_rad(max_back_degrees), deg_to_rad(max_forward_degrees))
	if pivoting:
		lean = -deg_to_rad(max_back_degrees)
	# A inclinação é contra a velocidade ao frear; no pivô o corpo já vira para o lado novo,
	# então ela passa de "para trás" a "de lado" conforme ele gira.
	var tilt := (heading if speed > 0.001 else forward) * lean
	_pitch_target = tilt.dot(forward)
	_side_target = tilt.dot(Vector3.UP.cross(forward))


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if not skeleton or not _resolve(skeleton):
		return
	delta = maxf(delta, 0.0)
	roll = _settle(roll, _roll_target if engaged else 0.0, roll_smoothing, delta)
	pitch = _settle(pitch, _pitch_target if engaged else 0.0, pitch_smoothing, delta)
	side = _settle(side, _side_target if engaged else 0.0, pitch_smoothing, delta)
	if engaged:
		_step_dip(delta)
	else:
		_dip_speed = 0.0
		dip = move_toward(dip, 0.0, dip_release_speed * delta)
	if roll == 0.0 and pitch == 0.0 and side == 0.0 and dip == 0.0:
		return
	var units := maxf(absf(skeleton.global_basis.get_scale().y), 0.01)
	_apply_roll(skeleton, roll, ground_clearance / units)
	_apply_dip(skeleton, dip / units)
	_apply_tilt(skeleton, (_forward * pitch + _left * side))


## Suaviza para o alvo; perto de zero e sem alvo, zera de vez.
func _settle(value: float, target: float, rate: float, delta: float) -> float:
	value = lerpf(value, target, 1.0 - exp(-rate * delta))
	if target == 0.0 and absf(value) < 0.0002:
		return 0.0
	return value


func _step_dip(delta: float) -> void:
	var left := delta
	while left > 0.0:
		var step := minf(left, 1.0 / 240.0)
		var pull := -dip_frequency * dip_frequency * dip - 2.0 * dip_damping * dip_frequency * _dip_speed
		_dip_speed += pull * step
		dip = maxf(0.0, dip + _dip_speed * step)
		left -= step
	if dip == 0.0 and _dip_speed <= 0.0:
		_dip_speed = 0.0
	elif dip < 0.0005 and absf(_dip_speed) < 0.01:
		dip = 0.0
		_dip_speed = 0.0


func _resolve(skeleton: Skeleton3D) -> bool:
	if _resolved:
		return _bones_ok
	_resolved = true
	_bones_ok = _find_bones(skeleton)
	return _bones_ok


## Procura os ossos uma vez; sem quadril, coluna e peito o HeroLean fica parado.
func _find_bones(skeleton: Skeleton3D) -> bool:
	_hips = skeleton.find_bone(hips_bone)
	_spine = skeleton.find_bone(spine_bone)
	_chest = skeleton.find_bone(chest_bone)
	_feet.clear()
	for foot: StringName in foot_bones:
		var index := skeleton.find_bone(foot)
		if index >= 0:
			_feet.append(index)
	_legs.clear()
	for side_name: String in ["Left", "Right"]:
		var leg := PackedInt32Array([skeleton.find_bone(side_name + "UpperLeg"),
				skeleton.find_bone(side_name + "LowerLeg"), skeleton.find_bone(side_name + "Foot")])
		if not leg.has(-1):
			_legs.append(leg)
	var left_hip := skeleton.find_bone("LeftUpperLeg")
	var right_hip := skeleton.find_bone("RightUpperLeg")
	if left_hip >= 0 and right_hip >= 0:
		var across := skeleton.get_bone_global_rest(left_hip).origin - skeleton.get_bone_global_rest(right_hip).origin
		across.y = 0.0
		if not across.is_zero_approx():
			_left = across.normalized()
			_forward = _left.cross(Vector3.UP)
	return _hips >= 0 and _spine >= 0 and _chest >= 0


## Curva: quadril e coluna giram juntos em volta da linha dos pés (no chão, sob o quadril,
## na direção da frente). Depois o quadril sobe ou desce para o pé mais baixo ficar na altura
## de antes: o de dentro não afunda e o de apoio, do lado de fora, não sai do chão.
func _apply_roll(skeleton: Skeleton3D, angle: float, clearance: float) -> void:
	if absf(angle) < 0.00001:
		return
	var before := _sink(skeleton, clearance)
	var hips := skeleton.get_bone_global_pose(_hips)
	var turn := _tilt_basis(_left * angle)
	var pivot := Vector3(hips.origin.x, 0.0, hips.origin.z)
	var rolled := Transform3D(turn, pivot - turn * pivot) * hips
	_set_global_pose(skeleton, _hips, rolled)
	var lift := _sink(skeleton, clearance) - before
	if absf(lift) > 0.00001:
		rolled.origin.y += lift
		_set_global_pose(skeleton, _hips, rolled)


## Pouso: o quadril desce `depth` (espaço do esqueleto) e as pernas dobram para cada pé
## continuar onde estava.
func _apply_dip(skeleton: Skeleton3D, depth: float) -> void:
	if depth < 0.00001:
		return
	var feet: Array[Transform3D] = []
	for leg in _legs:
		feet.append(skeleton.get_bone_global_pose(leg[2]))
	var hips := skeleton.get_bone_global_pose(_hips)
	hips.origin.y -= depth
	_set_global_pose(skeleton, _hips, hips)
	for i in _legs.size():
		_reach(skeleton, _legs[i], feet[i])


## Tronco: Spine e Chest giram para deitar na direção de `tilt` (o tamanho é o ângulo).
func _apply_tilt(skeleton: Skeleton3D, tilt: Vector3) -> void:
	var angle := tilt.length()
	if angle < 0.00001:
		return
	for part: Array in [[_spine, spine_share], [_chest, 1.0 - spine_share]]:
		var bone: int = part[0]
		var pose := skeleton.get_bone_global_pose(bone)
		pose.basis = _tilt_basis(tilt * float(part[1])) * pose.basis
		_set_global_pose(skeleton, bone, pose)


## Giro que deita o "cima" na direção horizontal de `tilt` pelo ângulo |tilt|.
func _tilt_basis(tilt: Vector3) -> Basis:
	var angle := tilt.length()
	if angle < 0.00001:
		return Basis.IDENTITY
	return Basis(Vector3.UP.cross(tilt / angle).normalized(), angle)


## Quanto o pé mais baixo está abaixo do chão mais a folga (espaço do esqueleto).
func _sink(skeleton: Skeleton3D, clearance: float) -> float:
	var sink := -INF
	for foot in _feet:
		sink = maxf(sink, skeleton.get_bone_global_rest(foot).origin.y + clearance
				- skeleton.get_bone_global_pose(foot).origin.y)
	return sink


## Perna de dois ossos: dobra o joelho para a distância do quadril ao pé alvo, aponta a coxa
## para ele e devolve ao pé o giro que ele tinha.
func _reach(skeleton: Skeleton3D, leg: PackedInt32Array, target: Transform3D) -> void:
	var hip := skeleton.get_bone_global_pose(leg[0])
	var knee := skeleton.get_bone_global_pose(leg[1])
	var ankle := skeleton.get_bone_global_pose(leg[2]).origin
	var thigh := knee.origin - hip.origin
	var shin := ankle - knee.origin
	var a := thigh.length()
	var b := shin.length()
	if a < 0.0001 or b < 0.0001:
		return
	var reach := clampf(hip.origin.distance_to(target.origin), absf(a - b) + 0.001, a + b - 0.001)
	var to_hip := -thigh / a
	var to_ankle := shin / b
	var current := acos(clampf(to_hip.dot(to_ankle), -1.0, 1.0))
	var wanted := acos(clampf((a * a + b * b - reach * reach) / (2.0 * a * b), -1.0, 1.0))
	var axis := to_hip.cross(to_ankle)
	# Perna reta: o joelho dobra para a frente (eixo para a direita do corpo).
	axis = axis.normalized() if axis.length_squared() > 0.000001 else -_left
	var bend := Basis(axis, wanted - current)
	var shin_basis := bend * knee.basis.orthonormalized()
	var hip_basis := hip.basis.orthonormalized()
	skeleton.set_bone_pose_rotation(leg[1], (hip_basis.inverse() * shin_basis).get_rotation_quaternion())
	var from := knee.origin + bend * shin - hip.origin
	var to := target.origin - hip.origin
	if from.length_squared() < 0.000001 or to.length_squared() < 0.000001:
		return
	var swing := Basis(Quaternion(from.normalized(), to.normalized()))
	var parent := skeleton.get_bone_parent(leg[0])
	var parent_basis := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	skeleton.set_bone_pose_rotation(leg[0], (parent_basis.inverse() * swing * hip_basis).get_rotation_quaternion())
	var foot_parent := swing * shin_basis
	skeleton.set_bone_pose_rotation(leg[2],
			(foot_parent.inverse() * target.basis.orthonormalized()).get_rotation_quaternion())


## Põe um osso numa pose do espaço do esqueleto (posição e giro; a escala fica).
func _set_global_pose(skeleton: Skeleton3D, bone: int, pose: Transform3D) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var local := skeleton.get_bone_global_pose(parent).affine_inverse() * pose if parent >= 0 else pose
	skeleton.set_bone_pose_position(bone, local.origin)
	skeleton.set_bone_pose_rotation(bone, local.basis.orthonormalized().get_rotation_quaternion())
