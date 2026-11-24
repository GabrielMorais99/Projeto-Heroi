extends SceneTree
func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_run.call_deferred()
func _gw(sec: float) -> void:
	while sec > 0.0:
		await physics_frame
		sec -= get_root().get_physics_process_delta_time() * Engine.time_scale
func _run() -> void:
	await _gw(0.3)
	var trust: Node = root.get_node("Trust")
	var player: Node = current_scene.get_node("Player")
	var d := [0]
	player.prescience_dodged.connect(func(p): d[0] += 1)
	trust.add(-40.0, &"teste")
	print("tier=", trust.get_tier(), " trust=", trust.value)
	await _gw(6.0)
	print("tier0 | hp=%.0f desvios=%d" % [player.get_node("Health").current, d[0]])
	quit()
