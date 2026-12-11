extends SceneTree
## Mede a reação na arena real, com os golpes do herói e a física a cada passo.

const START := Vector3(0, 300.02, 0)
const GRUNT := "res://scenes/enemies/enemy_grunt.tscn"

var hero: CharacterBody3D
var enemy: CharacterBody3D
var anim: AnimationPlayer
var dimension: Node
var failed: bool = false
var death_frame: int = -1
var defeat_frame: int = -1
var dissolve_frame: int = -1
var dissolve_position: Vector3


func _initialize() -> void:
	create_timer(90.0, true, false, true).timeout.connect(func() -> void:
		push_error("O teste de reação dos inimigos excedeu 90 s.")
		quit(1))
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	print("%s | %s" % ["OK" if ok else "FALHOU", label])
	failed = failed or not ok


func _run() -> void:
	load("res://scripts/enemies/enemy_grunt.gd").calm = true
	var arena := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	for spawner: String in ["EnemySpawner", "IntruderSpawner", "BossSpawner"]:
		arena.get_node(NodePath(spawner)).free()
	for node: Node in get_nodes_in_group(&"enemies"):
		node.free()
	var pad := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	collider.shape = box
	pad.add_child(collider)
	pad.position.y = 299.5
	arena.add_child(pad)
	hero = arena.get_node(^"Player")
	dimension = root.get_node(^"Dimension")
	await _standing(false)
	await _standing(true)
	await _heavy(false)
	await _followup(false)
	await _followup(true)
	await _stored_reactions()
	await _death()
	await _death(true)
	await _heavy(true)
	load("res://scripts/enemies/enemy_grunt.gd").calm = false
	quit(1 if failed else 0)


func _spawn() -> void:
	if is_instance_valid(enemy):
		enemy.free()
	hero.global_position = START
	hero.velocity = Vector3.ZERO
	hero.reset_physics_interpolation()
	(hero.get_node(^"CameraRig") as Node3D).rotation.y = 0.0
	enemy = (load(GRUNT) as PackedScene).instantiate() as CharacterBody3D
	enemy.position = START + Vector3.RIGHT * 1.4
	current_scene.add_child(enemy)
	enemy.health.max_health = 10000.0
	enemy.health.restore()
	anim = enemy.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	await process_frame
	for tick in 16:
		await physics_frame


func _hit(id: String, across: float = 0.0) -> void:
	var attack: Resource = load("res://data/combat/%s.tres" % id)
	var hit: RefCounted = load("res://scripts/combat/hit_data.gd").new()
	hit.attack = attack
	hit.attacker = hero
	hit.damage = attack.damage
	hit.hitstun = attack.hitstun_frames / 60.0
	hit.layer = dimension.layer
	hit.knockback_world = Vector3(attack.knockback.z, attack.knockback.y, across)
	_check(enemy.get_node(^"Hurtbox").receive_hit(hit), "A hurtbox recebeu %s" % id)


func _standing(stagger: bool) -> void:
	await _spawn()
	var visual := enemy.get_node(^"Visual") as Node3D
	visual.rotation.y = -PI / 2.0
	var yaw := visual.rotation.y
	var biggest_step := 0.0
	var start := enemy.position
	var tick_count := 0
	var faced_at := INF
	var stagger_clip := false
	_hit("light_3" if stagger else "light_1")
	_check(enemy.state == enemy.State.HITSTUN and enemy.staggered == stagger, "Força do atordoamento")
	var hz := Engine.physics_ticks_per_second
	for tick in hz:
		await physics_frame
		var step := absf(angle_difference(yaw, visual.rotation.y))
		biggest_step = maxf(biggest_step, step)
		yaw = visual.rotation.y
		if absf(angle_difference(yaw, PI / 2.0)) < 0.01:
			faced_at = minf(faced_at, (tick + 1.0) / hz)
		stagger_clip = stagger_clip or anim.assigned_animation == &"p/Idle_Shield_Break"
		if enemy.state == enemy.State.HITSTUN:
			tick_count += 1
	var travel := enemy.position.x - start.x
	_check(faced_at <= 0.12 and biggest_step <= 0.3, "Virou em %.3f s, passo máximo %.3f rad" % [faced_at, biggest_step])
	_check(enemy.state == enemy.State.IDLE, "Terminou a reação e voltou a ficar parado")
	if stagger:
		_check(stagger_clip and (tick_count + 1.0) / hz >= enemy.stats.stagger_time, "Tocou o cambaleio pelo tempo mínimo")
		_check(travel >= 0.8 and travel <= 1.6, "O terceiro leve deslocou %.3f m" % travel)
	else:
		_check(travel > 0.0 and travel < 0.3, "O primeiro leve deslocou %.3f m" % travel)


func _heavy(on_plane: bool) -> void:
	await _spawn()
	if on_plane:
		dimension.plane_axis = Vector3.RIGHT
		dimension.plane_origin = hero.global_position
		dimension.force_layer(1)
		enemy.get_node(^"PlaneLock").drag_to(1)
	var start := enemy.position
	_hit("heavy_1", 5.0 if on_plane else 0.0)
	_check(enemy.state == enemy.State.LAUNCHED, "O pesado lançou o capanga")
	var hz := Engine.physics_ticks_per_second
	var airborne := false
	var launch_clip := false
	var getup_clip := false
	var floor_ticks := 0
	var up_ticks := 0
	var landing_x := start.x
	var drift := 0.0
	for tick in 3 * hz:
		await physics_frame
		drift = maxf(drift, absf(enemy.position.z - start.z))
		airborne = airborne or enemy.position.y > start.y + 0.05
		launch_clip = launch_clip or anim.assigned_animation == &"p/Hit_Knockback"
		if enemy.is_getting_up():
			up_ticks += 1
			getup_clip = getup_clip or anim.assigned_animation == &"p/LayToIdle"
		elif enemy.state == enemy.State.KNOCKDOWN:
			if floor_ticks == 0:
				landing_x = enemy.position.x
			floor_ticks += 1
		elif enemy.state == enemy.State.IDLE:
			break
	var travel := enemy.position.x - start.x
	_check(airborne and launch_clip and enemy.position.x > landing_x and floor_ticks > 0, "Voou, caiu de costas e deslizou")
	_check(travel >= 1.5 and travel <= 3.5, "O pesado deslocou %.3f m" % travel)
	_check(absi(floor_ticks - roundi(enemy.stats.getup_time * hz)) <= 1, "Tempo deitado em passos: %d" % floor_ticks)
	_check(getup_clip and absi(up_ticks - roundi(enemy.stats.getup_duration * hz)) <= 1, "Tempo levantando em passos: %d" % up_ticks)
	_check(enemy.state == enemy.State.IDLE and enemy.velocity.slide(Vector3.UP).is_zero_approx(), "Terminou a levantada em repouso")
	if on_plane:
		_check(drift < 0.001, "Desvio máximo do plano: %.5f m" % drift)
		dimension.force_layer(0)


func _followup(during_getup: bool) -> void:
	await _spawn()
	_hit("heavy_1")
	for tick in 2 * Engine.physics_ticks_per_second:
		await physics_frame
		if not during_getup:
			if enemy.is_getting_up():
				_check(false, "O capanga começou a levantar antes de parar o deslizamento")
				return
			if enemy.state == enemy.State.KNOCKDOWN and enemy.velocity.slide(Vector3.UP).length() < 0.05:
				# Simula a chegada do dash quando o alvo já parou de deslizar.
				hero.global_position = enemy.global_position + Vector3.LEFT * 2.4
				hero.velocity = Vector3.ZERO
				hero._face(Vector3.RIGHT, 0.0)
				hero.reset_physics_interpolation()
				break
			continue
		# Para atingir o alvo enquanto levanta, acompanha o recuo a pé.
		var gap := enemy.position.x - hero.position.x
		if gap > 2.3:
			Input.action_press(&"move_right")
		else:
			Input.action_release(&"move_right")
		if enemy.state == enemy.State.KNOCKDOWN and enemy.is_getting_up() == during_getup and gap <= 2.3:
			break
	_check(enemy.state == enemy.State.KNOCKDOWN and enemy.is_getting_up() == during_getup, "Alcançou o alvo na fase pedida")
	var hp: float = enemy.health.current
	Input.action_press(&"move_right")
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = &"attack_light"
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	for tick in Engine.physics_ticks_per_second:
		await physics_frame
		if enemy.health.current < hp:
			break
	Input.action_release(&"move_right")
	_check(enemy.health.current < hp and enemy.state == enemy.State.KNOCKDOWN and not enemy.is_getting_up()
			and enemy._state_left >= enemy.stats.getup_time + enemy.stats.getup_duration - 0.02,
			"O leve direcional acertou e reiniciou o tempo deitado (levantando=%s)" % during_getup)
	while hero.get_node(^"AttackRunner").is_attacking() or Engine.time_scale == 0.0:
		await physics_frame


func _stored_reactions() -> void:
	await _spawn()
	var edit := enemy.get_node(^"EditTarget")
	edit.frozen = true
	_hit("light_3")
	edit.unfreeze()
	_check(enemy.state == enemy.State.HITSTUN and enemy.staggered, "O terceiro leve guardado causou cambaleio")
	edit.frozen = true
	_hit("heavy_1")
	edit.unfreeze()
	_check(enemy.state == enemy.State.LAUNCHED and enemy.velocity.y >= enemy.stats.knockdown_lift,
			"O pesado guardado lançou o capanga")
	for tick in 2 * Engine.physics_ticks_per_second:
		await physics_frame
		if enemy.is_getting_up():
			break
	_check(enemy.is_getting_up(), "O capanga começou a levantar depois do pesado guardado")
	edit.frozen = true
	_hit("light_1")
	edit.unfreeze()
	_check(enemy.state == enemy.State.KNOCKDOWN and is_equal_approx(enemy._state_left,
			enemy.stats.getup_time + enemy.stats.getup_duration), "O leve guardado reiniciou o tempo deitado")
	await process_frame


func _on_dissolved() -> void:
	dissolve_frame = Engine.get_physics_frames()
	dissolve_position = enemy.global_position


func _death(frozen: bool = false) -> void:
	await _spawn()
	death_frame = -1
	defeat_frame = -1
	dissolve_frame = -1
	var edit := enemy.get_node(^"EditTarget")
	edit.frozen = frozen
	enemy.health.current = 1.0
	enemy.connect(&"died", func() -> void: death_frame = Engine.get_physics_frames())
	enemy.connect(&"defeated", func(_launched: bool) -> void: defeat_frame = Engine.get_physics_frames())
	hero.get_node(^"Fx").connect(&"dissolved", _on_dissolved, CONNECT_ONE_SHOT)
	var frame := Engine.get_physics_frames()
	var hz := Engine.physics_ticks_per_second
	var delay: float = enemy.stats.corpse_time
	var start := enemy.global_position
	_hit("heavy_1")
	_check(death_frame == frame and defeat_frame == frame and dissolve_frame == -1, "A derrota saiu no impacto, antes dos blocos")
	_check(not enemy.is_in_group(&"enemies"), "O corpo saiu do grupo de inimigos no golpe final")
	if frozen:
		await create_timer(1.2, false, true).timeout
		_check(is_instance_valid(enemy) and dissolve_frame == -1, "O corpo congelado esperou 1,2 s sem soltar blocos")
		if not is_instance_valid(enemy):
			return
		edit.unfreeze()
		frame = Engine.get_physics_frames()
	var clip := false
	for tick in 2 * hz:
		await physics_frame
		if not is_instance_valid(enemy):
			break
		clip = clip or anim.assigned_animation == &"p/Hit_Knockback"
	_check(clip and dissolve_position.x >= start.x + 1.0, "O corpo caiu e percorreu pelo menos 1 m até os blocos")
	_check(dissolve_frame >= frame + ceili(delay * hz) - 1, "Os blocos esperaram o tempo do corpo")
	_check(not is_instance_valid(enemy) and Engine.get_physics_frames() - dissolve_frame <= ceili(0.2 * hz),
			"O corpo sumiu ao fim do encolhimento")
