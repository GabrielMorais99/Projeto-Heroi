extends SceneTree

# Combate menos previsível (tarefa 038): jogadas sorteadas, finta, recuo e o
# comportamento antigo quando nada está configurado.

const GRUNT_SCENE := "res://scenes/enemies/enemy_grunt.tscn"
const STATS := "res://data/enemies/grunt_stats.tres"
const SPOT := Vector3(0, 0.05, 12)

var player: CharacterBody3D
var failed: bool = false


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	# Com a Presciência segurada o herói desvia sozinho e a luta não acaba no meio do teste.
	Input.action_press("prescience")
	create_timer(90.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	push_error("O teste das jogadas dos inimigos excedeu 90 s.")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	failed = failed or not condition


func _wait(seconds: float) -> void:
	await create_timer(seconds, false, true).timeout


func _press(action: StringName) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await physics_frame
	event = InputEventAction.new()
	event.action = action
	Input.parse_input_event(event)


# Capanga com uma cópia das fichas do Vaia, ajustada pelo teste.
func _spawn(tune: Callable, distance: float = 3.0) -> CharacterBody3D:
	var grunt := (load(GRUNT_SCENE) as PackedScene).instantiate() as CharacterBody3D
	var stats := (load(STATS) as Resource).duplicate()
	tune.call(stats)
	grunt.set(&"stats", stats)
	current_scene.add_child(grunt)
	player.global_position = SPOT
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	grunt.global_position = SPOT + Vector3(distance, 0, 0)
	grunt.reset_physics_interpolation()
	return grunt


# Golpe de abertura de cada ataque (o primeiro depois de um aviso).
func _openers(grunt: CharacterBody3D, count: int, limit: float) -> Array[StringName]:
	var openers: Array[StringName] = []
	var runner := grunt.get_node("AttackRunner")
	var previous: int = grunt.get("state")
	var elapsed := 0.0
	while openers.size() < count and elapsed < limit:
		await physics_frame
		elapsed += 1.0 / 60.0
		var state: int = grunt.get("state")
		if state == grunt.State.ATTACK and previous == grunt.State.WINDUP and runner.current_attack:
			openers.append(runner.current_attack.id)
		previous = state
		# O herói fica no lugar: quem se afasta volta para a luta.
		if player.global_position.distance_to(SPOT) > 4.0:
			player.global_position = SPOT
			player.velocity = Vector3.ZERO
	return openers


func _run() -> void:
	await _wait(0.8)
	player = current_scene.get_node("Player")
	for node: Node in current_scene.get_children():
		if node.name.contains("Spawner") or node.name.contains("Dummy") or node.name.contains("Director"):
			node.free()
	await _wait(0.2)

	# 1. Sem nada configurado, a abertura é sempre a mesma.
	var plain := _spawn(func(stats: Resource) -> void:
		stats.set(&"patterns", [] as Array[EnemyPattern])
		for field: StringName in [&"windup_jitter", &"cooldown_jitter", &"feint_chance", &"combo_cut_chance", &"evade_chance"]:
			stats.set(field, 0.0)
		stats.set(&"circle_flip_interval", Vector2.ZERO)
		stats.set(&"attack_cooldown", 0.2))
	var same := await _openers(plain, 3, 12.0)
	var base_id: StringName = (plain.get("stats").get("attack") as AttackData).id
	_check(same.size() == 3 and same.all(func(id: StringName) -> bool: return id == base_id),
			"sem jogadas configuradas a abertura é sempre %s: %s" % [base_id, same])
	_check(is_equal_approx(plain.call("_reach"), plain.get("stats").get("attack_range")),
			"sem jogadas o alcance é o do inimigo")
	plain.free()
	await _wait(0.2)

	# 2. Com jogadas, as aberturas variam e não repetem em seguida.
	var varied := _spawn(func(stats: Resource) -> void:
		for field: StringName in [&"feint_chance", &"evade_chance"]:
			stats.set(field, 0.0)
		stats.set(&"attack_cooldown", 0.2))
	var openers := await _openers(varied, 7, 30.0)
	var distinct := {}
	var repeated := false
	for index: int in openers.size():
		distinct[openers[index]] = true
		repeated = repeated or (index > 0 and openers[index] == openers[index - 1])
	_check(openers.size() == 7 and distinct.size() >= 2, "aberturas variam em 7 ataques: %s" % [openers])
	_check(not repeated, "a mesma jogada não sai duas vezes seguidas")
	varied.free()
	await _wait(0.2)

	# 3. Aviso falso: aviso, passo de lado, aviso curto e golpe.
	var feinter := _spawn(func(stats: Resource) -> void:
		stats.set(&"feint_chance", 1.0)
		stats.set(&"evade_chance", 0.0)
		stats.set(&"windup_jitter", 0.0))
	var stepped := false
	var short_windup := false
	var struck := false
	var elapsed := 0.0
	while not struck and elapsed < 8.0:
		await physics_frame
		elapsed += 1.0 / 60.0
		var state: int = feinter.get("state")
		if state == feinter.State.CHASE and feinter.get("_feint_step_left") > 0.0:
			stepped = true
		if stepped and state == feinter.State.WINDUP:
			short_windup = short_windup or is_equal_approx(feinter.get("windup_total"), feinter.get("stats").get("feint_windup"))
		if short_windup and state == feinter.State.ATTACK:
			struck = true
	_check(stepped, "o aviso falso vira passo de lado")
	_check(short_windup, "depois do passo vem o aviso curto")
	_check(struck, "a finta termina em golpe")
	feinter.free()
	await _wait(0.2)

	# 4. Recuo: o herói começa um golpe e o inimigo livre salta para trás.
	var dodger := _spawn(func(stats: Resource) -> void:
		stats.set(&"evade_chance", 1.0)
		stats.set(&"feint_chance", 0.0), 2.2)
	await _wait(0.1)
	dodger.call("_set_state", dodger.State.RECOVER, 3.0)
	await physics_frame
	var before := dodger.global_position.distance_to(player.global_position)
	await _press(&"attack_light")
	await _wait(0.3)
	var after := dodger.global_position.distance_to(player.global_position)
	_check(after - before > 0.8, "o inimigo recuou do golpe do herói (%.2f m -> %.2f m)" % [before, after])
	dodger.free()
	await _wait(0.2)

	# 5. Ocupado (no aviso), ele não recua.
	var busy := _spawn(func(stats: Resource) -> void:
		stats.set(&"evade_chance", 1.0)
		stats.set(&"feint_chance", 0.0), 2.2)
	await _wait(0.1)
	busy.call("_set_state", busy.State.WINDUP, 3.0)
	await _press(&"attack_light")
	await physics_frame
	_check(busy.get("state") != busy.State.RECOVER, "no meio do aviso o inimigo não recua")
	busy.free()

	Input.action_release("prescience")
	await _wait(0.2)
	quit(1 if failed else 0)
