extends SceneTree

const GRUNT_SCENE := "res://scenes/enemies/enemy_grunt.tscn"
const BOSS_SCENE := "res://scenes/enemies/enemy_boss.tscn"
const BLOCKS_SHADER := "res://shaders/styles/blocks.gdshader"
const START_X: float = 70.0
const FLOOR_Y: float = 0.01

var dimension: Node
var failed: bool = false


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	push_error("O teste da camada Blocos excedeu 60 s.")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	failed = failed or not condition


func _build_arena() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	current_scene = arena
	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(180, 2, 100)
	collider.shape = shape
	floor_body.position = Vector3.DOWN
	floor_body.add_child(collider)
	arena.add_child(floor_body)
	var player := load("res://scenes/player/player.tscn").instantiate() as CharacterBody3D
	player.position.y = FLOOR_Y
	arena.add_child(player)


func _spawn(path: String, layer: int) -> CharacterBody3D:
	var enemy := load(path).instantiate() as CharacterBody3D
	var plane: Node = enemy.get_node("PlaneLock")
	# Mantém o inimigo na camada durante todo o teste, sem prazo de retorno ao Real.
	plane.home_layer = layer
	enemy.hunting = true
	enemy.position = Vector3(START_X, FLOOR_Y, 0.0)
	current_scene.add_child(enemy)
	return enemy


func _place_far(enemy: CharacterBody3D) -> void:
	enemy.global_position = Vector3(START_X, FLOOR_Y, 0.0)
	enemy.velocity = Vector3.ZERO
	enemy.reset_physics_interpolation()


func _run() -> void:
	seed(27027)
	_build_arena()
	dimension = root.get_node("Dimension")
	var blocks_layer: int = dimension.layer_count() - 1
	var blocks: Resource = dimension.layer_style(blocks_layer)
	_check(dimension.layer_count() == 9 and blocks.id == &"blocks"
			and dimension.layer_name(blocks_layer) == "Blocos"
			and dimension.layer_style(blocks_layer - 1).id == &"glitch", "Blocos encerra as nove camadas depois da Glitch")
	var banish: Resource = load("res://data/edits/banish.tres")
	_check(blocks in banish.style_cycle, "Blocos aparece no ciclo visual do Exílio")
	dimension.force_layer(blocks_layer)
	var filter: ColorRect = dimension._filter
	var material := filter.material as ShaderMaterial
	_check(filter.visible and material != null and material.shader.resource_path == BLOCKS_SHADER,
			"o filtro ativo usa o shader Blocos")

	var grunt := _spawn(GRUNT_SCENE, blocks_layer)
	await _check_trips(grunt)
	grunt.hunting = false
	_place_far(grunt)
	await physics_frame
	await _check_without_trips(grunt, grunt.State.IDLE, 4, "o capanga parado na Blocos")

	grunt.hunting = true
	await _check_hit(grunt)
	var plane: Node = grunt.get_node("PlaneLock")
	dimension.force_layer(0)
	plane.home_layer = 0
	plane.move_to_layer(0)
	_place_far(grunt)
	# O Exílio pode exibir o filtro no Real sem ativar a mecânica da camada.
	dimension.set_style(blocks, false)
	await create_timer(maxf(blocks.enemy_trip_length, grunt.stats.getup_time) + grunt.stats.getup_duration, false, true).timeout
	await _check_without_trips(grunt, grunt.State.CHASE, 6, "o mesmo capanga no Real com o filtro Blocos")
	grunt.free()

	dimension.force_layer(blocks_layer)
	var boss := _spawn(BOSS_SCENE, blocks_layer)
	await create_timer(boss.breach_delay + 0.1).timeout
	_check(boss.visible and boss.is_physics_processing() and boss.get_node("PlaneLock").layer == blocks_layer,
			"a Montadora completou a entrada na Blocos")
	_place_far(boss)
	await _check_without_trips(boss, boss.State.CHASE, 6, "a Montadora na Blocos", 3.0)
	quit(1 if failed else 0)


func _check_trips(enemy: CharacterBody3D) -> void:
	var ticks := Engine.physics_ticks_per_second
	var health: Node = enemy.get_node("Health")
	var initial_health: float = health.current
	var count := 0
	var advances := 0
	var recoveries := 0
	var last_state: int = enemy.state
	var fall_x: float = enemy.position.x
	var advanced_this_fall := false
	var durations_correct := true
	for frame: int in range(7 * ticks + ceili((0.7 + enemy.stats.getup_duration) * ticks) + 2):
		# Observa inícios durante 7 s e dá tempo para a última queda terminar.
		if frame >= 7 * ticks and last_state != enemy.State.KNOCKDOWN:
			break
		await physics_frame
		if enemy.state == enemy.State.KNOCKDOWN and last_state == enemy.State.CHASE:
			count += 1
			fall_x = enemy.position.x
			advanced_this_fall = false
			durations_correct = durations_correct and is_equal_approx(enemy._state_left, 0.7 + enemy.stats.getup_duration)
		elif last_state == enemy.State.KNOCKDOWN:
			if enemy.state == enemy.State.CHASE:
				recoveries += 1
			elif not advanced_this_fall and enemy.position.x < fall_x:
				advances += 1
				advanced_this_fall = true
		last_state = enemy.state
	_check(count >= 2 and is_equal_approx(health.current, initial_health),
			"em 7 s de caça ocorreram %d tropeços sem levar golpe" % count)
	_check(count > 0 and advances == count and durations_correct, "cada tropeço avançou para a frente e respeitou o tempo deitado e o de levantar")
	_check(count > 0 and recoveries == count, "o capanga levantou e voltou a caçar após cada tropeço")


## `min_seconds`: quanto tempo, no mínimo, ele precisa passar no estado esperado (a chefe
## para no meio por causa dos próprios padrões de luta).
func _check_without_trips(enemy: CharacterBody3D, expected_state: int, seconds: int, label: String,
		min_seconds: float = -1.0) -> void:
	var expected_frames := 0
	var fell := false
	var ticks := Engine.physics_ticks_per_second
	for _frame: int in range(seconds * ticks):
		await physics_frame
		if enemy.state == expected_state:
			var speed := absf(enemy.velocity.x)
			if (expected_state == enemy.State.CHASE and speed > 1.0) \
					or (expected_state == enemy.State.IDLE and is_zero_approx(speed)):
				expected_frames += 1
		fell = fell or enemy.state == enemy.State.KNOCKDOWN
	var needed := (seconds - 1) * ticks if min_seconds < 0.0 else roundi(min_seconds * ticks)
	_check(not fell and expected_frames > needed, "%s ficou %d s sem tropeçar (caiu=%s, quadros caçando=%d)" % [label, seconds, fell, expected_frames])


func _check_hit(enemy: CharacterBody3D) -> void:
	for _frame: int in range(4 * Engine.physics_ticks_per_second):
		await physics_frame
		if enemy.state == enemy.State.KNOCKDOWN:
			break
	var health: Node = enemy.get_node("Health")
	var before: float = health.current
	var hit: RefCounted = load("res://scripts/combat/hit_data.gd").new()
	hit.damage = 5.0
	hit.hitstun = 0.1
	hit.layer = dimension.layer
	var was_down: bool = enemy.state == enemy.State.KNOCKDOWN
	var accepted: bool = was_down and enemy.get_node("Hurtbox").receive_hit(hit)
	_check(accepted and is_equal_approx(health.current, before - hit.damage), "o golpe causou dano no capanga caído")
