extends SceneTree

var player: CharacterBody3D
var max_attackers := 0
var player_hp_min := 1000.0
var bad_timescale := false

func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_run.call_deferred()

func _grunts() -> Array:
	return current_scene.get_node("EnemySpawner").get_children().filter(func(n): return n.has_method("_holds_token"))

func _press(action: String, hold: int = 1) -> void:
	var e := InputEventAction.new(); e.action = action; e.pressed = true
	Input.parse_input_event(e)
	for i in hold: await physics_frame
	var r := InputEventAction.new(); r.action = action; r.pressed = false
	Input.parse_input_event(r)

func _sample() -> void:
	if player == null: return
	var n := 0
	for g in _grunts():
		if g.get("state") == 2 or g.get("state") == 3: n += 1
	max_attackers = max(max_attackers, n)
	var hp: float = player.get_node("Health").current
	player_hp_min = min(player_hp_min, hp)

func _wait(n: int) -> void:
	for i in n:
		await physics_frame
		_sample()

func _states() -> String:
	var s := []
	for g in _grunts(): s.append("%s:%s hp=%.0f d=%.1f" % [g.name, ["IDLE","CHASE","WINDUP","ATTACK","RECOVER","HITSTUN","LAUNCHED","KNOCKDOWN","DEAD"][g.get("state")], g.get_node("Health").current, g.global_position.distance_to(player.global_position)])
	return ", ".join(s)

func _run() -> void:
	await _wait(30)
	player = current_scene.get_node("Player")
	print("T0 | ", _states())
	await _wait(600)   # 5 s parado: inimigos devem chegar e atacar
	print("T5s | attackers_max=%d player_hp_min=%.0f timescale=%.2f | %s" % [max_attackers, player_hp_min, Engine.time_scale, _states()])
	# mata o grunt mais proximo com combos
	for round in 12:
		var target = null
		var best := 1e9
		for g in _grunts():
			var d: float = g.global_position.distance_to(player.global_position)
			if g.get("state") != 8 and d < best: best = d; target = g
		if target == null: break
		var dir: Vector3 = (target.global_position - player.global_position); dir.y = 0
		player.get_node("Visual").rotation.y = atan2(-dir.x, -dir.z)
		await _press("attack_light"); await _wait(14)
		await _press("attack_light"); await _wait(14)
		await _press("attack_light"); await _wait(30)
	print("POS-COMBOS | grunts=%d timescale=%.2f | %s" % [_grunts().size(), Engine.time_scale, _states()])
	await _wait(500)
	print("RESPAWN? | grunts=%d | %s" % [_grunts().size(), _states()])
	quit()
