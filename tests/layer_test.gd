extends SceneTree

var player: CharacterBody3D
var dodges := 0
var perfects := 0

func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_run.call_deferred()

func _press(action: String) -> void:
	var e := InputEventAction.new(); e.action = action; e.pressed = true
	Input.parse_input_event(e)
	await physics_frame
	var r := InputEventAction.new(); r.action = action; r.pressed = false
	Input.parse_input_event(r)

func _gw(sec: float) -> void:
	while sec > 0.0:
		await physics_frame
		sec -= get_root().get_physics_process_delta_time() * Engine.time_scale

func _grunts() -> Array:
	return current_scene.get_node("EnemySpawner").get_children().filter(func(n): return n.has_method("_holds_token"))

func _info(tag: String) -> void:
	var dim: Node = root.get_node("Dimension")
	var trust: Node = root.get_node("Trust")
	var st := []
	for g in _grunts():
		st.append("%s L%d %s" % [g.name.substr(0, 12), g.get_node("PlaneLock").layer, ["IDLE","CHASE","WINDUP","ATTACK","RECOVER","HITSTUN","LAUNCHED","KNOCKDOWN","DEAD"][g.get("state")]])
	print("%s | heroi L%d (%s) hp=%.0f trust=%.1f tier=%d dodges=%d | %s" % [tag, dim.layer, dim.layer_name(dim.layer), player.get_node("Health").current, trust.value, trust.get_tier(), dodges, ", ".join(st)])

func _run() -> void:
	await _gw(0.3)
	player = current_scene.get_node("Player")
	player.prescience_dodged.connect(func(p): dodges += 1)
	var dim: Node = root.get_node("Dimension")
	var trust: Node = root.get_node("Trust")
	_info("T0")
	await _gw(6.0)
	_info("A) 6s parado no Real, tier 2 (presciencia)")
	await _press("dimension_shift"); await _gw(0.3)
	var hp_before: float = player.get_node("Health").current
	var d0 := dodges
	await _gw(5.0)
	_info("B) 5s na camada 2D (capangas no Real)")
	print("   B check: hp igual=%s, sem desvios=%s" % [str(player.get_node("Health").current == hp_before), str(dodges == d0)])
	# volta ao Real: ciclo completo
	while dim.layer != 0:
		await _press("dimension_shift"); await _gw(0.35)
	# C) arrasto: mata a IA perto, usa o boneco
	current_scene.get_node("EnemySpawner").free()
	var dummy: Node3D = current_scene.get_node("ArenaDummyA")
	player.global_position = Vector3(1.4, 0.05, 8.2); player.get_node("Visual").rotation.y = 0.0; player.reset_physics_interpolation()
	await _gw(0.3)
	await _press("attack_light"); await _gw(0.12)
	await _press("dimension_shift"); await _gw(0.3)
	print("C) arrasto: heroi L%d, boneco L%d, outro boneco L%d" % [dim.layer, dummy.get_node("PlaneLock").layer, current_scene.get_node("ArenaDummyB").get_node("PlaneLock").layer])
	await _press("attack_light"); await _gw(0.3)
	print("   combo no boneco arrastado: %s" % dummy.get_node("Combo").text)
	await _press("dimension_shift"); await _gw(0.3)
	print("   heroi saiu: heroi L%d, boneco L%d (deve voltar a 0)" % [dim.layer, dummy.get_node("PlaneLock").layer])
	await _gw(1.0)
	await _press("dimension_shift"); await _gw(0.3)
	print("   sem combo recente: heroi L%d, boneco L%d (deve ser 0)" % [dim.layer, dummy.get_node("PlaneLock").layer])
	trust.value = 10.0
	trust.add(-1.0, &"teste")
	quit()
