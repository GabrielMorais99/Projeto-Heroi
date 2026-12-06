extends SceneTree

var failed: bool = false
var cuts: int = 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	create_timer(25.0, true, false, true).timeout.connect(func() -> void:
		print("FALHOU | tempo limite do teste da espada")
		quit(1))
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("%s | %s" % ["OK" if ok else "FALHOU", label])
	failed = failed or not ok


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	# Segura por alguns quadros: um toque de um quadro só pode cair entre dois passos da física.
	for i in 3:
		await physics_frame
	var release := InputEventAction.new()
	release.action = action
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	await physics_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event)
	var release := InputEventKey.new()
	release.physical_keycode = code
	root.push_input(release)
	await process_frame


func _wait_until(condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 2500
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await physics_frame
	return condition.call()


# O boneco registra impactos. A vida permite medir cada golpe, mesmo durante o hitstop.
func _health(dummy: CharacterBody3D) -> Health:
	var health := Health.new()
	health.max_health = 200.0
	dummy.add_child(health)
	dummy.get_node("Hurtbox").hit_received.connect(func(hit: RefCounted) -> void: health.damage(hit.damage))
	dummy.set_physics_process(false)
	return health


func _attacking(attacks: Node, id: StringName) -> bool:
	return attacks.current_attack != null and attacks.current_attack.id == id


func _run() -> void:
	while not current_scene:
		await process_frame
	current_scene.get_node("EnemySpawner").free()
	# O Intruso tem gerador próprio: sem tirá-lo, ele acerta o herói e corta os golpes do teste.
	current_scene.get_node("IntruderSpawner").free()
	for enemy: Node in get_nodes_in_group(&"enemies"):
		if not enemy.name.begins_with("ArenaDummy"):
			enemy.free()
	var player: CharacterBody3D = current_scene.get_node("Player")
	var attacks: Node = player.get_node("AttackRunner")
	var transmute: Node = player.get_node("Transmute")
	var visual: Node = player.get_node("Visual/Model/Hero")
	var blade := visual.find_child("Sword", true, false) as Node3D
	var rift: Node = current_scene.get_node("RealityRift")
	var near_dummy: CharacterBody3D = current_scene.get_node("ArenaDummyA")
	var far_dummy: CharacterBody3D = current_scene.get_node("ArenaDummyB")
	near_dummy.global_position = player.global_position + Vector3.RIGHT * 7.0
	far_dummy.global_position = player.global_position + Vector3.LEFT * 7.0
	var near_hp := _health(near_dummy)
	var far_hp := _health(far_dummy)
	player.dimension_cut.connect(func(_attack: Resource) -> void: cuts += 1)
	await create_timer(0.3).timeout
	await _press(&"attack_heavy")
	_check(await _wait_until(func() -> bool: return _attacking(attacks, &"heavy_1")), "forte sem espada")
	await visual.set_transformed(true)
	_check(player.sword == null and attacks.move_set == player.move_set and not blade.visible,
			"transformação sozinha mantém os chutes")
	await visual.set_transformed(false)

	var prop := PickupProp.new()
	prop.position = current_scene.to_local(player.global_position)
	current_scene.add_child(prop)
	var prompt := prop.get_node("Prompt") as Label3D
	_check(await _wait_until(func() -> bool: return prompt.is_visible_in_tree()), "aviso de alcance")
	await _key(KEY_G)
	_check(transmute.held == prop and not prompt.visible, "G pega o objeto e esconde o aviso")
	await _key(KEY_B)
	if not await _wait_until(func() -> bool: return player.sword != null):
		_check(false, "B equipa a espada")
		quit(1)
		return
	_check(transmute.held == null and blade.is_visible_in_tree() and attacks.move_set == player.sword.move_set,
			"B converte o objeto na espada comum")

	var refill := PickupProp.new()
	refill.position = current_scene.to_local(player.global_position)
	current_scene.add_child(refill)
	player.sword_left = 5.0
	await _key(KEY_B)
	_check(await _wait_until(func() -> bool: return player.sword_left > 5.0 and transmute.held == null),
			"B pega outro objeto ao alcance e renova a espada")

	for id: StringName in [&"sword_light_1", &"sword_light_2", &"sword_light_3"]:
		near_dummy.global_position = player.global_position + player.facing_direction * 1.7
		var before := near_hp.current
		await _press(&"attack_light")
		_check(await _wait_until(func() -> bool: return _attacking(attacks, id)), "combo: %s" % id)
		_check(await _wait_until(func() -> bool: return near_hp.current < before), "%s: vida %.1f" % [id, near_hp.current])
	_check(await _wait_until(func() -> bool: return not attacks.is_attacking()), "fim dos três cortes")

	var lock: Node = near_dummy.get_node("PlaneLock")
	near_dummy.global_position = player.global_position + player.facing_direction * 1.8
	lock.exile(1)
	var exiled_hp := near_hp.current
	await _press(&"attack_heavy")
	_check(await _wait_until(func() -> bool: return _attacking(attacks, &"sword_heavy")), "K usa o corte forte comum")
	_check(await _wait_until(func() -> bool: return not attacks.is_attacking()), "fim do corte comum")
	_check(near_hp.current == exiled_hp and not lock.awake, "forte comum preserva o exilado")

	await visual.set_transformed(true)
	var remaining: float = player.sword_left
	await create_timer(1.0, true, false, true).timeout
	_check(not rift.is_playing(), "coluna da transformação terminou")
	far_dummy.global_position = player.global_position + player.facing_direction * 10.0
	near_dummy.global_position = player.global_position + player.facing_direction * 2.0
	await _press(&"attack_heavy")
	_check(await _wait_until(func() -> bool: return _attacking(attacks, &"dimension_cut")), "K transformado inicia o corte")
	_check(await _wait_until(func() -> bool: return cuts == 1 and rift.is_playing()), "rasgo no quadro ativo")
	_check(await _wait_until(func() -> bool: return far_hp.current < far_hp.max_health and near_hp.current < exiled_hp),
			"corte a 10 m e entre camadas: vidas %.1f e %.1f" % [far_hp.current, near_hp.current])
	_check(lock.awake, "o corte acordou o exilado")
	_check(await _wait_until(func() -> bool: return not rift.is_playing()), "rasgo fechado")
	_check(player.sword_left == remaining, "duração congelada: %.2f s" % remaining)

	await _wait_until(func() -> bool: return not attacks.is_attacking())
	await _press(&"attack_light")
	_check(await _wait_until(func() -> bool: return attacks.can_cancel()), "janela de emenda do leve")
	await _press(&"attack_heavy")
	_check(await _wait_until(func() -> bool: return _attacking(attacks, &"dimension_cut")), "forte emendado também corta a dimensão")
	await visual.set_transformed(false)
	_check(_attacking(attacks, &"dimension_cut"), "reverter preserva o ataque em curso")
	player.sword_left = 0.1
	_check(await _wait_until(func() -> bool: return player.sword == null and not blade.visible),
			"espada expirada e recolhida")
	_check(attacks.move_set == player.move_set, "conjunto original restaurado")
	await _press(&"attack_heavy")
	_check(await _wait_until(func() -> bool: return _attacking(attacks, &"heavy_1")), "K voltou ao chute pesado")
	# Deixa o golpe e os sons terminarem: som tocando na saída vira "resources still in use".
	await _wait_until(func() -> bool: return not attacks.is_attacking())
	await create_timer(1.2, true, false, true).timeout
	quit(1 if failed else 0)
