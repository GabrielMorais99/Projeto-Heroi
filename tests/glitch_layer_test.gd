extends SceneTree

const GRUNT_SCENE := "res://scenes/enemies/enemy_grunt.tscn"
const BOSS_SCENE := "res://scenes/enemies/enemy_boss.tscn"
const GLITCH_SHADER := "res://shaders/styles/glitch.gdshader"
const FLOOR_Y: float = 0.01

var player: CharacterBody3D
var dimension: Node
var failed: bool = false


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	push_error("O teste da camada Glitch excedeu 60 s.")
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
	player = load("res://scenes/player/player.tscn").instantiate() as CharacterBody3D
	player.position.y = FLOOR_Y
	arena.add_child(player)


func _spawn(path: String, x: float, layer: int) -> CharacterBody3D:
	var enemy := load(path).instantiate() as CharacterBody3D
	var plane: Node = enemy.get_node("PlaneLock")
	# Mantém a camada por todo o teste, sem o prazo normal de retorno ao Real.
	plane.home_layer = layer
	enemy.hunting = true
	enemy.position = Vector3(x, FLOOR_Y, 0.0)
	current_scene.add_child(enemy)
	return enemy


func _place(enemy: CharacterBody3D, x: float) -> void:
	enemy.global_position = Vector3(x, FLOOR_Y, 0.0)
	enemy.velocity = Vector3.ZERO
	enemy.reset_physics_interpolation()


func _run() -> void:
	seed(26026)
	_build_arena()
	dimension = root.get_node("Dimension")
	# A Glitch é a oitava camada (índice 7); camadas novas entram depois dela.
	var glitch_layer := 7
	_check(dimension.layer_count() >= 8 and dimension.layer_style(glitch_layer).id == &"glitch"
			and dimension.layer_name(glitch_layer) == "Glitch", "Glitch é a oitava camada")
	dimension.force_layer(glitch_layer)
	var filter: ColorRect = dimension._filter
	var material := filter.material as ShaderMaterial
	_check(filter.visible and material != null and material.shader.resource_path == GLITCH_SHADER,
			"o filtro ativo usa o shader Glitch")

	var first := _spawn(GRUNT_SCENE, 35.0, glitch_layer)
	var second := _spawn(GRUNT_SCENE, -35.0, glitch_layer)
	await _check_rhythm(first, second)
	second.free()
	await _check_attack_and_hit(first)
	await _check_review_cases(first)

	var plane: Node = first.get_node("PlaneLock")
	dimension.force_layer(0)
	plane.home_layer = 0
	plane.move_to_layer(0)
	_place(first, 35.0)
	# O mesmo filtro pode aparecer no Real pelo Exílio, sem ativar a mecânica.
	dimension.set_style(dimension.layer_style(glitch_layer), false)
	await _check_uninterrupted_chase(first, "o mesmo capanga no Real")
	first.free()

	dimension.force_layer(glitch_layer)
	var boss := _spawn(BOSS_SCENE, 35.0, glitch_layer)
	await create_timer(boss.breach_delay + 0.1).timeout
	_check(boss.visible and boss.is_physics_processing() and boss.get_node("PlaneLock").layer == glitch_layer,
			"a chefe completou a entrada na Glitch")
	_place(boss, 55.0)
	await _check_uninterrupted_chase(boss, "a chefe na Glitch")
	quit(1 if failed else 0)


func _check_rhythm(first: CharacterBody3D, second: CharacterBody3D) -> void:
	var tick_rate := Engine.physics_ticks_per_second
	var first_starts: Array[int] = []
	var second_starts: Array[int] = []
	var streak: int = 0
	var stops: int = 0
	var state_held: int = first.state
	var time_held: float = first._state_left
	var first_was_stopped: bool = false
	var second_was_stopped: bool = false
	var chased: bool = false
	for frame: int in range(4 * tick_rate):
		await physics_frame
		var first_stopped: bool = first.hiccup_active
		var second_stopped: bool = second.hiccup_active
		var stationary := Vector2(first.velocity.x, first.velocity.z).is_zero_approx()
		chased = chased or (first.state == first.State.CHASE and not stationary)
		if first_stopped and not first_was_stopped:
			first_starts.append(frame)
			state_held = first.state
			time_held = first._state_left
			streak = 0
		if first_stopped and stationary and first.state == state_held and first._state_left == time_held:
			streak += 1
			if streak == ceili(0.15 * tick_rate):
				stops += 1
		else:
			streak = 0
		if second_stopped and not second_was_stopped:
			second_starts.append(frame)
		first_was_stopped = first_stopped
		second_was_stopped = second_stopped
	_check(chased and stops >= 2, "em 4 s de caça ocorreram %d travadas de pelo menos 0,15 s" % stops)
	_check(not first_starts.is_empty() and not second_starts.is_empty() and first_starts != second_starts,
			"os dois capangas têm ritmos diferentes")


func _check_attack_and_hit(enemy: CharacterBody3D) -> void:
	var runner: Node = enemy.get_node("AttackRunner")
	# Isola a fronteira entre o começo do ataque e a travada, sem esperar que coincidam por acaso.
	enemy._hiccup_left = 0.0
	enemy._hiccup_wait = 0.001
	enemy._begin_attack()
	var attack: Resource = runner.current_attack
	var elapsed: float = runner._elapsed
	await create_timer(0.10, false, true).timeout
	_check(enemy.hiccup_active and enemy.state == enemy.State.ATTACK
			and runner.current_attack == attack and runner._elapsed == elapsed, "o tempo do golpe parou durante a travada")
	var anim: AnimationPlayer = enemy.get_node("Visual/Model/Look")._anim
	if anim:
		_check(is_zero_approx(anim.speed_scale), "a animação ficou com velocidade zero durante a travada")
	await create_timer(0.16, false, true).timeout
	_check(not enemy.hiccup_active and runner.current_attack == attack and runner._elapsed > elapsed,
			"o mesmo golpe avançou depois da travada")

	enemy._hiccup_wait = 0.001
	await create_timer(0.06, false, true).timeout
	var edit: Node = enemy.get_node("EditTarget")
	var health: Node = enemy.get_node("Health")
	var hurtbox: Area3D = enemy.get_node("Hurtbox")
	var before: float = health.current
	var hit: RefCounted = load("res://scripts/combat/hit_data.gd").new()
	hit.damage = 5.0
	hit.hitstun = 0.3
	hit.knockback_world = Vector3.RIGHT * 3.0
	hit.layer = dimension.layer
	var was_stuck: bool = enemy.hiccup_active
	var accepted: bool = hurtbox.receive_hit(hit)
	_check(was_stuck and accepted and is_equal_approx(health.current, before - hit.damage)
			and is_zero_approx(edit._stored_hitstun) and edit._stored_knockback.is_zero_approx()
			and enemy.state == enemy.State.HITSTUN and enemy.velocity.x > 0.0,
			"a pancada durante a travada aplicou dano, recuo e atordoamento na hora")


# Casos achados na revisão cruzada: nada de travar com a hitbox aberta, no ar ou atordoado.
func _check_review_cases(enemy: CharacterBody3D) -> void:
	await create_timer(0.8, false, true).timeout
	var runner: Node = enemy.get_node("AttackRunner")
	# Golpe já na fase ativa: a travada sorteada espera o fim dela.
	enemy._hiccup_left = 0.0
	enemy._hiccup_wait = 100.0  # sem travada no preparo: o teste quer a fase ativa
	enemy._begin_attack()
	var startup: float = runner.current_attack.startup_frames / 60.0
	await create_timer(startup + 0.02, false, true).timeout
	var in_active: bool = enemy.state == enemy.State.ATTACK and not runner.is_in_startup()
	enemy._hiccup_wait = 0.001
	await physics_frame
	await physics_frame
	_check(in_active and not enemy.hiccup_active,
			"com a hitbox aberta o capanga não trava (ativo=%s, travado=%s)" % [in_active, enemy.hiccup_active])
	await create_timer(0.8, false, true).timeout

	# Atordoado e jogado para o lado: a travada não come o recuo.
	var hit: RefCounted = load("res://scripts/combat/hit_data.gd").new()
	hit.damage = 1.0
	hit.hitstun = 0.5
	hit.knockback_world = Vector3.RIGHT * 6.0
	hit.layer = dimension.layer
	enemy.get_node("Hurtbox").receive_hit(hit)
	_check(is_zero_approx(enemy._hiccup_wait), "a pancada sorteia de novo a próxima travada")
	enemy._hiccup_wait = 0.001
	var stuck := false
	for _tick in 12:
		await physics_frame
		stuck = stuck or enemy.hiccup_active
	_check(not stuck and enemy.state == enemy.State.HITSTUN, "atordoado o capanga não trava e segue o recuo")
	await create_timer(0.8, false, true).timeout


func _check_uninterrupted_chase(enemy: CharacterBody3D, label: String) -> void:
	var moving: bool = false
	var stopped: bool = false
	for _frame: int in range(4 * Engine.physics_ticks_per_second):
		await physics_frame
		moving = moving or (enemy.state == enemy.State.CHASE and absf(enemy.velocity.x) > 0.1)
		stopped = stopped or enemy.hiccup_active
	_check(moving and not stopped, "%s perseguiu por 4 s sem travadas" % label)
