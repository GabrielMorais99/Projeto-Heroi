class_name HeroCombos
extends Node
## Combo pronto de realidade: uma sequência encadeada que o herói executa sozinho num alvo.
## Ele some e reaparece atrás do inimigo, lança, estala levando-o para uma dimensão 2D,
## chuta lá dentro, volta ao Real jogando o alvo para o alto e fecha com um chute pesado.
## Cada passo usa as mesmas regras do jogo (golpes do MoveSet, Estalo, arrasto de camada).

@export var action_key: Key = KEY_C
@export var reach: float = 12.0
## Distância do alvo em que o herói reaparece.
@export var blink_gap: float = 1.25

var busy: bool = false

@onready var _player := get_parent() as PlayerController
@onready var _attacks := _player.get_node(^"AttackRunner") as AttackRunner
@onready var _facing := _player.get_node(^"Visual") as Node3D
@onready var _rig := _player.get_node(^"CameraRig") as Node3D

var _next_layer: int = 1


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo or key.physical_keycode != action_key:
		return
	if busy or _player.health.is_dead() or _player.wall_mode:
		return
	var target := _nearest_enemy()
	if target:
		get_viewport().set_input_as_handled()
		_run(target)


func _nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_distance := reach
	for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
		var body := enemy as Node3D
		var lock := enemy.get_node_or_null(^"PlaneLock") as PlaneLock
		if not body or not lock or not lock.is_with_hero() or not body.visible:
			continue
		var distance := body.global_position.distance_to(_player.global_position)
		if distance <= best_distance:
			best = body
			best_distance = distance
	return best


# Procura o golpe pelo id, seguindo as rotas do MoveSet.
func _find_attack(id: StringName) -> AttackData:
	var pending: Array[AttackData] = [_player.move_set.ground_light, _player.move_set.ground_heavy]
	var seen: Array[AttackData] = []
	while not pending.is_empty():
		var attack: AttackData = pending.pop_back()
		if attack == null or attack in seen:
			continue
		if attack.id == id:
			return attack
		seen.append(attack)
		pending.append(attack.next_light)
		pending.append(attack.next_heavy)
	return null


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


# Some e reaparece colado no alvo, do lado oposto ao que ele estava, já olhando para ele.
func _blink_to(target: Node3D) -> void:
	var away := _player.global_position - target.global_position
	away.y = 0.0
	if Dimension.is_2d():
		var side := signf(away.dot(Dimension.plane_axis))
		away = Dimension.plane_axis * (-side if side != 0.0 else 1.0)
	else:
		away = -away.normalized() if not away.is_zero_approx() else Vector3.BACK
	_player.dashed.emit()
	var where := target.global_position + away.normalized() * blink_gap
	where.y = target.global_position.y
	_player.global_position = where
	_player.velocity = Vector3.ZERO
	var look := target.global_position
	look.y = _facing.global_position.y
	if not look.is_equal_approx(_facing.global_position):
		_facing.look_at(look)
	_player.reset_physics_interpolation()
	_player.dash_ended.emit()


func _strike(id: StringName) -> void:
	var attack := _find_attack(id)
	if attack:
		_attacks.start_attack(attack)


func _shift(layer: int) -> void:
	if Dimension.request_shift_to(layer, _player.global_position, _rig.global_basis.x):
		_player.call(&"_drag_victims")


func _run(target: Node3D) -> void:
	busy = true
	_player.reality_snap.emit(&"combo")
	# 1. Aparece atrás do alvo e lança.
	_blink_to(target)
	await _wait(0.1)
	_strike(&"launcher")
	await _wait(0.42)
	# 2. Estala: o alvo vai junto para uma dimensão 2D, e leva outro chute lá.
	if is_instance_valid(target) and Dimension.layer == 0:
		_shift(_next_layer)
		_next_layer = 1 + _next_layer % maxi(Dimension.layer_count() - 1, 1)
		await _wait(0.4)
		if is_instance_valid(target):
			_blink_to(target)
			await _wait(0.08)
			_strike(&"light_3")
			await _wait(0.5)
	# 3. Volta ao Real jogando o alvo para o alto e fecha com o chute pesado.
	if Dimension.layer != 0:
		_shift(0)
		await _wait(0.35)
	if is_instance_valid(target):
		_player.call(&"_teleport", target)
		_player.reality_snap.emit(&"teleport")
		await _wait(0.3)
	if is_instance_valid(target):
		_blink_to(target)
		await _wait(0.08)
		_strike(&"heavy_1")
		await _wait(0.5)
	busy = false
