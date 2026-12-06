extends SceneTree
## Combo pronto (C): sequência completa no Real, começo já no 2D, morte no meio e falta de espaço.

const ORIGIN := Vector3(0.0, 0.01, 0.0)

var player: CharacterBody3D
var combos: Node
var grunt: CharacterBody3D
var dimension: Node
var strikes: Array[StringName] = []
var failed := false


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	push_error("O teste do combo pronto excedeu 60 s.")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	failed = failed or not condition


func _wait(seconds: float) -> void:
	await create_timer(seconds, false, true).timeout


func _box(center: Vector3, extent: Vector3) -> StaticBody3D:
	var block := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = extent
	collider.shape = shape
	block.add_child(collider)
	block.position = center
	current_scene.add_child(block)
	return block


func _place(body: CharacterBody3D, spot: Vector3) -> void:
	body.global_position = spot
	body.velocity = Vector3.ZERO
	body.reset_physics_interpolation()


func _until_free(limit: float) -> float:
	var start := Time.get_ticks_msec()
	while combos.busy and Time.get_ticks_msec() - start < limit * 1000.0:
		await physics_frame
	return (Time.get_ticks_msec() - start) / 1000.0


func _reset() -> void:
	dimension.force_layer(0)
	await _wait(1.0)
	_place(player, ORIGIN)
	_place(grunt, ORIGIN + Vector3.FORWARD * 4.0)
	grunt.health.current = grunt.health.max_health
	strikes.clear()
	await physics_frame


func _run() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	current_scene = arena
	dimension = root.get_node("Dimension")
	dimension.plane_origin = Vector3.ZERO
	dimension.plane_axis = Vector3.RIGHT
	_box(Vector3.DOWN, Vector3(100, 2, 100))
	player = load("res://scenes/player/player.tscn").instantiate()
	current_scene.add_child(player)
	combos = player.get_node("Combos")
	grunt = load("res://scenes/enemies/enemy_grunt.tscn").instantiate()
	current_scene.add_child(grunt)
	grunt.set_physics_process(false)
	grunt.health.max_health = 100000.0
	# Sem nomes de classe: o script do teste compila antes de os autoloads existirem.
	player.get_node("AttackRunner").attack_started.connect(func(attack: Resource) -> void: strikes.append(attack.id))
	await physics_frame
	await physics_frame
	await _check_full_in_real()
	await _check_start_in_2d()
	await _check_target_freed()
	await _check_death_aborts()
	await _check_no_room()
	_check(is_equal_approx(Engine.time_scale, 1.0), "escala de tempo final %.2f" % Engine.time_scale)
	quit(1 if failed else 0)


func _check_full_in_real() -> void:
	await _reset()
	var layers: Array[int] = []
	dimension.layer_changed.connect(func(new_layer: int, _old: int) -> void: layers.append(new_layer), CONNECT_ONE_SHOT)
	_check(combos._start(grunt) and combos.busy, "combo começou no Real")
	var took := await _until_free(5.0)
	_check(not combos.busy and took < 4.0, "combo terminou em %.2f s" % took)
	_check(layers.size() == 1 and layers[0] != 0, "estalou para uma camada 2D")
	_check(dimension.layer == 0, "voltou ao Real no fim")
	_check(strikes == [&"launcher", &"light_3", &"heavy_1"], "golpes: %s" % [strikes])


func _check_start_in_2d() -> void:
	await _reset()
	dimension.force_layer(1)
	await physics_frame
	_place(grunt, dimension.project_to_plane(player.global_position + Vector3.RIGHT * 3.0))
	grunt.get_node("PlaneLock").drag_to(1)
	await physics_frame
	_check(combos._nearest_enemy() == grunt, "achou o capanga na mesma camada 2D")
	_check(combos._start(grunt), "combo começou já no 2D")
	await _until_free(5.0)
	_check(&"light_3" in strikes, "o chute do 2D aconteceu mesmo começando nele: %s" % [strikes])
	_check(dimension.layer == 0, "voltou ao Real no fim")


# O alvo some (morre e é apagado) no meio do combo: o combo segue sem erro de script.
func _check_target_freed() -> void:
	await _reset()
	var victim: CharacterBody3D = load("res://scenes/enemies/enemy_grunt.tscn").instantiate()
	current_scene.add_child(victim)
	victim.set_physics_process(false)
	_place(victim, ORIGIN + Vector3.FORWARD * 4.0)
	_place(grunt, ORIGIN + Vector3.RIGHT * 30.0)
	await physics_frame
	_check(combos._start(victim), "combo começou no alvo que vai sumir")
	await _wait(0.2)
	victim.free()
	var took := await _until_free(5.0)
	_check(not combos.busy and took < 4.0, "alvo apagado no meio: o combo terminou em %.2f s" % took)
	_check(dimension.layer == 0, "voltou ao Real depois do alvo sumir")


func _check_death_aborts() -> void:
	await _reset()
	_check(combos._start(grunt), "combo começou antes da morte")
	await _wait(0.2)
	player.health.damage(player.health.current)
	var took := await _until_free(2.0)
	_check(not combos.busy and took < 1.0, "morte encerrou o combo em %.2f s" % took)
	_check(strikes.size() <= 1, "nenhum golpe depois da morte: %s" % [strikes])
	await _wait(1.2)


func _check_no_room() -> void:
	await _reset()
	var wall := _box(ORIGIN + Vector3(0, 2, -6.5), Vector3(6, 4, 3))
	await physics_frame
	await physics_frame
	var before := player.global_position
	_check(not combos._start(grunt) and not combos.busy, "sem espaço atrás do alvo o combo não começa")
	_check(before.distance_to(player.global_position) < 0.05, "herói ficou no lugar")
	wall.free()
