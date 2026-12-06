class_name HeroCombos
extends Node
## Combo pronto de realidade: uma sequência encadeada que o herói executa sozinho num alvo.
## Ele some e reaparece atrás do inimigo, lança, estala levando-o para uma dimensão 2D,
## chuta lá dentro, volta ao Real jogando o alvo para o alto e fecha com um chute pesado.
## Cada passo usa as mesmas regras do jogo (golpes do MoveSet, Estalo, arrasto de camada).

@export var action_key: Key = KEY_C
@export var reach: float = 12.0

var busy: bool = false

@onready var _player := get_parent() as PlayerController
@onready var _attacks := _player.get_node(^"AttackRunner") as AttackRunner
@onready var _rig := _player.get_node(^"CameraRig") as Node3D

var _next_layer: int = 1


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo or key.physical_keycode != action_key:
		return
	if busy or not _hero_free():
		return
	var target := _nearest_enemy()
	# A tecla só é consumida se o combo começar de fato (há espaço atrás do alvo).
	if target and _start(target):
		get_viewport().set_input_as_handled()


# O herói pode seguir com o combo: vivo, fora da parede, sem mira de Tele Push aberta.
func _hero_free() -> bool:
	return is_inside_tree() and not _player.health.is_dead() and not _player.wall_mode \
		and _player.paste_aim == null


# O alvo ainda vale: existe, está visível, vivo e na mesma camada do herói.
# Sem tipo no parâmetro: o alvo pode ter sido apagado durante uma espera do combo, e
# passar um objeto apagado a um parâmetro tipado já é erro antes da checagem.
func _target_ok(candidate: Variant) -> bool:
	if not is_instance_valid(candidate):
		return false
	var target := candidate as Node3D
	if not target or target.is_queued_for_deletion() or not target.is_visible_in_tree():
		return false
	var health := target.get_node_or_null(^"Health") as Health
	if health and health.is_dead():
		return false
	var lock := target.get_node_or_null(^"PlaneLock") as PlaneLock
	return lock != null and lock.is_with_hero()


func _nearest_enemy() -> Node3D:
	var best: Node3D = null
	var best_distance := reach
	for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
		var body := enemy as Node3D
		if not body or not _target_ok(body):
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


func _strike(id: StringName) -> void:
	var attack := _find_attack(id)
	if attack:
		_attacks.start_attack(attack)


## Troca de camada levando os inimigos por perto. Devolve se a troca aconteceu.
func _shift(layer: int) -> bool:
	if not Dimension.request_shift_to(layer, _player.global_position, _rig.global_basis.x):
		return false
	_player.call(&"_drag_victims")
	return true


# 1. Aparece atrás do alvo (síncrono). Sem espaço atrás dele, o combo não começa.
func _start(target: Node3D) -> bool:
	if not _player.blink_behind(target):
		return false
	busy = true
	_player.reality_snap.emit(&"combo")
	_run(target)
	return true


func _run(target: Node3D) -> void:
	await _sequence(target)
	busy = false


# O resto do combo. Depois de cada espera confere se o herói ainda pode seguir.
func _sequence(target: Node3D) -> void:
	await _wait(0.1)
	if not _hero_free():
		return
	_strike(&"launcher")
	await _wait(0.42)
	if not _hero_free():
		return
	# 2. Estala: o alvo vai junto para uma dimensão 2D e leva outro chute lá.
	# Se o combo começou já no 2D, o chute acontece na camada atual.
	var combo_layer := Dimension.layer
	if combo_layer == 0 and _target_ok(target) and _shift(_next_layer):
		combo_layer = Dimension.layer
		_next_layer = 1 + _next_layer % maxi(Dimension.layer_count() - 1, 1)
		await _wait(0.4)
		if not _hero_free():
			return
	if combo_layer != 0 and Dimension.layer == combo_layer and _target_ok(target) \
			and _player.blink_behind(target):
		await _wait(0.08)
		if not _hero_free():
			return
		_strike(&"light_3")
		await _wait(0.5)
		if not _hero_free():
			return
	# 3. Volta ao Real jogando o alvo para o alto e fecha com o chute pesado.
	# Se o jogador trocou de camada por conta própria no meio, o combo para ali.
	if Dimension.layer != 0:
		if Dimension.layer != combo_layer or not _shift(0):
			return
		await _wait(0.35)
		if not _hero_free():
			return
	if _target_ok(target):
		_player.teleport_target(target)
		_player.reality_snap.emit(&"teleport")
		await _wait(0.3)
		if not _hero_free():
			return
	if _target_ok(target) and _player.blink_behind(target):
		await _wait(0.08)
		if not _hero_free():
			return
		_strike(&"heavy_1")
		await _wait(0.5)
