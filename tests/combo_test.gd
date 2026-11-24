extends SceneTree

var dummy: CharacterBody3D
var player: CharacterBody3D

func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_run.call_deferred()

func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await physics_frame
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)

func _wait(n: int) -> void:
	var t := n / 120.0
	while t > 0.0:
		await physics_frame
		t -= get_root().get_physics_process_delta_time() * Engine.time_scale

func _log(tag: String) -> void:
	var lbl: Label3D = dummy.get_node("Combo")
	print("%s | combo=%s dummy_y=%.2f vy=%.2f dist=%.2f player_y=%.2f atk=%s" % [tag, lbl.text, dummy.global_position.y, dummy.velocity.y, Vector2(dummy.global_position.x - player.global_position.x, dummy.global_position.z - player.global_position.z).length(), player.global_position.y, str(player.get_node("AttackRunner").current_attack.id) if player.get_node("AttackRunner").current_attack else "-"])

func _run() -> void:
	await _wait(30)
	current_scene.get_node("EnemySpawner").free()
	player = current_scene.get_node("Player")
	dummy = current_scene.get_node("ArenaDummyA")
	player.global_position = Vector3(1.4, 0.05, 8.2)
	player.reset_physics_interpolation()
	await _wait(20)
	_log("inicio")
	await _press("attack_light"); await _wait(14); _log("L1")
	await _press("attack_light"); await _wait(14); _log("L2")
	await _press("attack_heavy"); await _wait(22); _log("H launcher")
	var e := InputEventAction.new(); e.action = "jump"; e.pressed = true; Input.parse_input_event(e)
	await _wait(14)
	var r := InputEventAction.new(); r.action = "jump"; r.pressed = false; Input.parse_input_event(r)
	await _wait(4); _log("pulo")
	await _press("attack_light"); await _wait(14); _log("air L1")
	await _press("attack_light"); await _wait(14); _log("air L2")
	await _press("attack_heavy"); await _wait(30); _log("air H")
	await _wait(1)
	await _wait(60); _log("fim")
	# buffer test: L pressed early during L1
	await _wait(150)
	await _press("attack_light"); await _wait(2)
	await _press("attack_light"); await _wait(30); _log("buffer L1->L2 (deve ser light_2 ou fim)")
	quit()
