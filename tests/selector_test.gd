extends SceneTree
var dim: Node
func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	_run.call_deferred()
func _key(action: String, pressed: bool) -> void:
	var e := InputEventAction.new(); e.action = action; e.pressed = pressed
	Input.parse_input_event(e)
func _real(sec: float) -> void:
	var end := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < end:
		await physics_frame
func _tap() -> void:
	_key("dimension_shift", true); await _real(0.05); _key("dimension_shift", false); await _real(0.35)
func _run() -> void:
	await _real(0.4)
	current_scene.get_node("EnemySpawner").free()
	current_scene.get_node("IntruderSpawner").free()
	dim = root.get_node("Dimension")
	await _tap(); print("toque 1 -> L%d (esperado 1)" % dim.layer)
	await _tap(); print("toque 2 -> L%d (esperado 0)" % dim.layer)
	# segurar e escolher a 4a dimensao (indice 3) com a direcao "baixo" (180 graus de 6 = slot 3)
	_key("dimension_shift", true); await _real(0.35)
	print("segurando: time_scale=%.2f" % Engine.time_scale)
	_key("move_back", true); await _real(0.15)
	_key("dimension_shift", false); _key("move_back", false); await _real(0.35)
	print("roda + baixo -> L%d %s (esperado 3), time_scale=%.2f" % [dim.layer, dim.layer_name(dim.layer), Engine.time_scale])
	await _tap(); print("toque no 2D -> L%d (esperado 0)" % dim.layer)
	await _tap(); print("toque no Real -> L%d (esperado 3, ultima 2D)" % dim.layer)
	# numero: segurar + tecla 5
	_key("dimension_shift", true); await _real(0.35)
	var k := InputEventKey.new(); k.physical_keycode = KEY_5; k.keycode = KEY_5; k.pressed = true
	Input.parse_input_event(k); await _real(0.05)
	k = InputEventKey.new(); k.physical_keycode = KEY_5; k.keycode = KEY_5; k.pressed = false
	Input.parse_input_event(k)
	pass
	_key("dimension_shift", false); await _real(0.35)
	print("roda + tecla 5 -> L%d %s (esperado 4)" % [dim.layer, dim.layer_name(dim.layer)])
	quit()
