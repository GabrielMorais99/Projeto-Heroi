extends SceneTree

# Preso na parede (tarefa 028): arremessado com força contra um muro, o inimigo vira cartaz
# colado nele até um golpe descolar.

const GRUNT_SCENE := "res://scenes/enemies/enemy_grunt.tscn"
const BOSS_SCENE := "res://scenes/enemies/enemy_boss.tscn"
const PAPER_SHADER := "res://shaders/paper_hero.gdshader"
const FLOOR_Y: float = 0.01
## Muro principal: face em x = WALL_FACE_X, normal -X.
const WALL_FACE_X: float = 63.0
const NORMAL := Vector3.LEFT
const LANE_Z: float = 0.0
const LOW_BOX_Z: float = 20.0
## Caixa baixa com um muro alto 0,25 m atrás dela.
const BACKED_BOX_Z: float = 30.0
const LANE_2D_Z: float = -20.0

var dimension: Node
var player: CharacterBody3D
var failed: bool = false


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	push_error("O teste do cartaz na parede excedeu 60 s.")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	failed = failed or not condition


func _wait(seconds: float) -> void:
	await create_timer(seconds, false, true).timeout


func _box(center: Vector3, size: Vector3) -> StaticBody3D:
	var block := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	block.add_child(collider)
	block.position = center
	current_scene.add_child(block)
	return block


func _build_arena() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	current_scene = arena
	_box(Vector3.DOWN, Vector3(180, 2, 100))
	# Muro alto de 4 m, e uma caixa baixa (0,6 m) noutra pista.
	_box(Vector3(WALL_FACE_X + 0.5, 2.0, LANE_Z), Vector3(1, 4, 10))
	_box(Vector3(WALL_FACE_X + 0.5, 0.3, LOW_BOX_Z), Vector3(1, 0.6, 4))
	_box(Vector3(WALL_FACE_X + 0.1, 0.3, BACKED_BOX_Z), Vector3(0.2, 0.6, 4))
	_box(Vector3(WALL_FACE_X + 0.75, 2.0, BACKED_BOX_Z), Vector3(1, 4, 4))
	_box(Vector3(WALL_FACE_X + 0.5, 2.0, LANE_2D_Z), Vector3(1, 4, 6))
	player = load("res://scenes/player/player.tscn").instantiate() as CharacterBody3D
	player.position = Vector3(0, FLOOR_Y, 40)
	arena.add_child(player)


func _spawn(path: String, spot: Vector3, layer: int = 0) -> CharacterBody3D:
	var enemy := load(path).instantiate() as CharacterBody3D
	enemy.get_node("PlaneLock").home_layer = layer
	enemy.position = spot
	current_scene.add_child(enemy)
	return enemy


# Arremessa como um golpe faria: atordoado (ou lançado) e com a velocidade dada.
func _throw(enemy: CharacterBody3D, spot: Vector3, speed: Vector3, launched: bool = false) -> void:
	enemy.global_position = spot
	enemy.reset_physics_interpolation()
	if launched:
		enemy._set_state(enemy.State.LAUNCHED)
	else:
		enemy._set_state(enemy.State.HITSTUN, 1.0)
	enemy.velocity = speed


func _wait_pinned(enemy: CharacterBody3D, seconds: float) -> bool:
	for _frame: int in range(roundi(seconds * Engine.physics_ticks_per_second)):
		await physics_frame
		if enemy.wall_pinned:
			return true
	return enemy.wall_pinned


# Quanto o Visual ainda tem de espessura na direção da normal (1 = intacto).
func _thickness(enemy: Node, normal: Vector3) -> float:
	var visual := enemy.get_node("Visual") as Node3D
	return (visual.global_basis.transposed() * normal).length()


func _has_paper(enemy: Node) -> bool:
	var meshes := enemy.get_node("Visual/Model").find_children("*", "GeometryInstance3D", true, false)
	for mesh: Node in meshes:
		var overlay := (mesh as GeometryInstance3D).material_overlay as ShaderMaterial
		if not overlay or overlay.shader.resource_path != PAPER_SHADER:
			return false
	return not meshes.is_empty()


func _hit(enemy: CharacterBody3D, knockback: Vector3, damage: float = 5.0) -> bool:
	var hit: RefCounted = load("res://scripts/combat/hit_data.gd").new()
	hit.damage = damage
	hit.hitstun = 0.3
	hit.knockback_world = knockback
	hit.layer = dimension.layer
	return enemy.get_node("Hurtbox").receive_hit(hit)


func _start(z: float = LANE_Z) -> Vector3:
	return Vector3(WALL_FACE_X - 0.55, FLOOR_Y, z)


# Cola um capanga novo no muro principal e devolve o capanga.
func _poster() -> CharacterBody3D:
	var grunt := _spawn(GRUNT_SCENE, _start())
	await physics_frame
	_throw(grunt, _start(), Vector3.RIGHT * 9.0)
	await _wait_pinned(grunt, 1.0)
	return grunt


func _run() -> void:
	seed(28028)
	_build_arena()
	dimension = root.get_node("Dimension")
	dimension.force_layer(0)
	# Treino: ninguém persegue; os casos que precisam de caça ligam de novo.
	var grunt_script: Script = load("res://scripts/enemies/enemy_grunt.gd")
	grunt_script.calm = true
	await physics_frame

	await _check_splat()
	await _check_air_splat()
	await _check_no_splat()
	await _check_no_attack(grunt_script)
	await _check_peel_by_hit()
	await _check_timeout()
	await _check_pause()
	await _check_suspend()
	await _check_exile()
	await _check_boss()
	await _check_hero_leaves()
	await _check_tele_push_poster()
	await _check_2d()
	grunt_script.calm = false
	# Deixa o som do último cartaz terminar: um som tocando na saída conta como vazamento.
	await _wait(1.2)
	quit(1 if failed else 0)


func _check_splat() -> void:
	var grunt := _spawn(GRUNT_SCENE, _start())
	for tick in Engine.physics_ticks_per_second:
		await physics_frame
		if grunt.is_on_floor():
			break
	var rest: Transform3D = grunt.get_node("Visual").transform
	var heavy: Resource = load("res://data/combat/heavy_1.tres")
	var hit: RefCounted = load("res://scripts/combat/hit_data.gd").new()
	hit.attack = heavy
	hit.damage = heavy.damage
	hit.hitstun = heavy.hitstun_frames / 60.0
	hit.knockback_world = Vector3.RIGHT * heavy.knockback.z + Vector3.UP * heavy.knockback.y
	hit.layer = dimension.layer
	var accepted: bool = grunt.get_node(^"Hurtbox").receive_hit(hit)
	_check(accepted and grunt.state == grunt.State.LAUNCHED and grunt.velocity.y >= grunt.stats.knockdown_lift,
			"O pesado lançou o capanga antes da colisão com o muro")
	var pinned: bool = await _wait_pinned(grunt, 1.0)
	var spot := grunt.global_position
	_check(pinned and grunt.velocity.is_zero_approx(), "a 9 m/s contra o muro de 4 m, colou parado")
	_check(_thickness(grunt, NORMAL) < 0.1, "o Visual achatou contra o muro (espessura %.3f)" % _thickness(grunt, NORMAL))
	_check(_has_paper(grunt), "o cartaz tem o traço de papel")
	_check(grunt.is_stunned() and not grunt.get_node("Visual").transform.is_equal_approx(rest), "colado conta como atordoado e mexeu só no Visual")
	await _wait(1.0)
	_check(grunt.wall_pinned and grunt.global_position.distance_to(spot) < 0.02, "continuou no mesmo lugar por 1 s")
	grunt.free()


func _check_air_splat() -> void:
	var grunt := _spawn(GRUNT_SCENE, _start())
	await physics_frame
	var start := _start() + Vector3.UP * 1.6
	_throw(grunt, start, Vector3.RIGHT * 9.0, true)
	var pinned: bool = await _wait_pinned(grunt, 1.0)
	var spot := grunt.global_position
	_check(pinned and spot.y > FLOOR_Y + 0.3, "lançado a 1,6 m, colou no ar (y = %.2f)" % spot.y)
	await _wait(1.0)
	_check(grunt.wall_pinned and grunt.global_position.distance_to(spot) < 0.02, "no ar, não caiu por 1 s")
	grunt.free()


func _check_no_splat() -> void:
	var slow := _spawn(GRUNT_SCENE, _start())
	await physics_frame
	_throw(slow, _start(), Vector3.RIGHT * 4.0)
	_check(not await _wait_pinned(slow, 1.0), "a 4 m/s contra o mesmo muro, não colou")
	slow.free()

	var low := _spawn(GRUNT_SCENE, _start(LOW_BOX_Z))
	await physics_frame
	_throw(low, _start(LOW_BOX_Z), Vector3.RIGHT * 9.0)
	_check(not await _wait_pinned(low, 1.0), "a 9 m/s contra uma caixa de 0,6 m, não colou")
	low.free()

	var backed := _spawn(GRUNT_SCENE, _start(BACKED_BOX_Z))
	await physics_frame
	_throw(backed, _start(BACKED_BOX_Z), Vector3.RIGHT * 9.0)
	_check(not await _wait_pinned(backed, 1.0), "contra uma caixa baixa com um muro 0,25 m atrás, não colou")
	backed.free()


func _check_no_attack(grunt_script: Script) -> void:
	var grunt: CharacterBody3D = await _poster()
	grunt_script.calm = false
	grunt.hunting = true
	player.global_position = grunt.global_position + NORMAL * 1.1
	player.global_position.y = FLOOR_Y
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	var hero_health: Node = player.get_node("Health")
	var before: float = hero_health.current
	var attacked := false
	for _frame: int in range(2 * Engine.physics_ticks_per_second):
		await physics_frame
		attacked = attacked or grunt.state in [grunt.State.WINDUP, grunt.State.ATTACK]
	_check(grunt.wall_pinned and not attacked and is_equal_approx(hero_health.current, before),
			"colado, com o herói encostado por 2 s, não preparou golpe nem causou dano")
	grunt_script.calm = true
	player.global_position = Vector3(0, FLOOR_Y, 40)
	player.reset_physics_interpolation()
	grunt.free()


func _check_peel_by_hit() -> void:
	var grunt := _spawn(GRUNT_SCENE, _start())
	await physics_frame
	var rest: Transform3D = grunt.get_node("Visual").transform
	_throw(grunt, _start(), Vector3.RIGHT * 9.0)
	await _wait_pinned(grunt, 1.0)
	var health: Node = grunt.get_node("Health")
	var before: float = health.current
	# O golpe empurra para dentro do muro; o descolar ignora e joga para fora.
	var accepted := _hit(grunt, Vector3.RIGHT * 9.0)
	_check(accepted and is_equal_approx(health.current, before - 5.0) and not grunt.wall_pinned,
			"um golpe causou dano e descolou o cartaz")
	_check(grunt.state == grunt.State.LAUNCHED and grunt.velocity.dot(NORMAL) > 0.0 and grunt.velocity.y > 0.0,
			"descolado, saiu lançado para cima e para fora do muro")
	_check(grunt.get_node("Visual").transform.is_equal_approx(rest) and not _has_paper(grunt),
			"o Visual voltou ao original e o papel saiu")

	# Logo depois de descolar, uma batida no muro não cola; passado o intervalo, cola de novo.
	# Começa quase encostado: a batida acontece de fato dentro do intervalo.
	await physics_frame
	var radius: float = (grunt.get_node("CollisionShape3D").shape as CapsuleShape3D).radius
	_throw(grunt, Vector3(WALL_FACE_X - radius - 0.05, FLOOR_Y, LANE_Z), Vector3.RIGHT * 9.0)
	var touched := false
	for _frame: int in range(6):
		await physics_frame
		touched = touched or grunt.is_on_wall()
	_check(touched and not grunt.wall_pinned and grunt._splat_cooldown_left > 0.0,
			"antes de 0,35 s do descolar, a batida no muro não colou")
	await _wait(0.4)
	_throw(grunt, _start(), Vector3.RIGHT * 9.0)
	_check(await _wait_pinned(grunt, 1.0), "passado o intervalo, colou de novo")
	grunt.free()


func _check_timeout() -> void:
	var grunt := _spawn(GRUNT_SCENE, _start())
	grunt.stats = grunt.stats.duplicate()
	grunt.stats.poster_duration = 1.0
	await physics_frame
	_throw(grunt, _start() + Vector3.UP * 1.0, Vector3.RIGHT * 9.0, true)
	await _wait_pinned(grunt, 1.0)
	_check(grunt.wall_pinned, "colou com o tempo curto de 1 s")
	await _wait(0.8)
	_check(grunt.wall_pinned, "ainda colado a 0,8 s")
	var knocked := false
	var peeled := false
	for _frame: int in range(2 * Engine.physics_ticks_per_second):
		await physics_frame
		peeled = peeled or not grunt.wall_pinned
		knocked = knocked or grunt.state == grunt.State.KNOCKDOWN
	_check(peeled and knocked, "o tempo acabou, descolou sozinho, caiu e passou por KNOCKDOWN")
	grunt.free()


func _check_pause() -> void:
	var grunt: CharacterBody3D = await _poster()
	var edit: Node = grunt.get_node("EditTarget")
	edit.freeze(5.0)
	_hit(grunt, Vector3.RIGHT * 9.0)
	await _wait(0.3)
	_check(edit.frozen and grunt.wall_pinned, "golpe no cartaz congelado ficou guardado e o cartaz ficou")
	edit.unfreeze()
	_check(not grunt.wall_pinned and grunt.state == grunt.State.LAUNCHED and grunt.velocity.dot(NORMAL) > 0.0,
			"soltar o tempo descolou o cartaz lançado para fora do muro")
	grunt.free()


func _check_suspend() -> void:
	var grunt := _spawn(GRUNT_SCENE, _start())
	await physics_frame
	var rest: Transform3D = grunt.get_node("Visual").transform
	_throw(grunt, _start(), Vector3.RIGHT * 9.0)
	await _wait_pinned(grunt, 1.0)
	var y := grunt.global_position.y
	var edit: Node = grunt.get_node("EditTarget")
	var release: Callable = edit.suspend(3.0, 0.25, 1.6, 18.0, 14.0)
	_check(not grunt.pin_to_wall(NORMAL, 8.0), "suspenso e subindo, o Tele Push não consegue colar")
	_check(release.is_valid() and not grunt.wall_pinned and grunt.get_node("Visual").transform.is_equal_approx(rest),
			"o Estalo Apontado descolou o cartaz e o Visual voltou")
	await _wait(0.4)
	_check(grunt.global_position.y > y + 1.0, "descolado, subiu com a suspensão")
	edit.clear_effects()
	grunt.free()


func _check_exile() -> void:
	var grunt := _spawn(GRUNT_SCENE, _start())
	await physics_frame
	var visual_rest: Transform3D = grunt.get_node("Visual").transform
	var model_rest: Transform3D = grunt.get_node("Visual/Model").transform
	_throw(grunt, _start(), Vector3.RIGHT * 9.0)
	await _wait_pinned(grunt, 1.0)
	var plane: Node = grunt.get_node("PlaneLock")
	plane.exile(2)
	_check(not grunt.wall_pinned and plane.is_exiled() and _has_paper(grunt),
			"o Exílio descolou o cartaz e o exilado manteve o papel")
	await _wait(0.6)
	plane.recall()
	await physics_frame
	_check(not plane.is_drawn() and grunt.get_node("Visual").transform.is_equal_approx(visual_rest)
			and grunt.get_node("Visual/Model").transform.is_equal_approx(model_rest),
			"depois do retorno, Visual e Visual/Model estão como no começo")
	grunt.free()


func _check_boss() -> void:
	var boss := _spawn(BOSS_SCENE, _start())
	await _wait(boss.breach_delay + 0.1)
	_throw(boss, _start(), Vector3.RIGHT * 9.0)
	_check(not await _wait_pinned(boss, 1.0), "a Montadora arremessada a 9 m/s não colou")
	boss.free()


func _check_hero_leaves() -> void:
	var grunt: CharacterBody3D = await _poster()
	dimension.plane_origin = Vector3(0, 0, LANE_2D_Z)
	dimension.plane_axis = Vector3.RIGHT
	dimension.force_layer(1)
	await _wait(0.3)
	_check(grunt.wall_pinned, "o herói trocou de dimensão e o cartaz que ficou no Real continuou colado")
	dimension.force_layer(0)
	await physics_frame
	_check(grunt.wall_pinned, "de volta ao Real, o cartaz continua lá")
	grunt.free()


func _check_tele_push_poster() -> void:
	var grunt: CharacterBody3D = await _poster()
	player.global_position = Vector3(grunt.global_position.x - 2.0, FLOOR_Y, LANE_Z)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await physics_frame
	# Mira aberta e cancelada (Q): o cartaz continua no muro, com o papel.
	_check(_open_tele_push() and grunt.wall_pinned, "o Tele Push mirou o cartaz sem descolar ainda")
	if player.paste_aim != null:
		player.paste_aim.cancel()
	await physics_frame
	_check(grunt.wall_pinned and _has_paper(grunt), "cancelar a mira deixou o cartaz colado e com papel")
	_check(_open_tele_push(), "abriu a mira de novo no cartaz")
	var floor_point := Vector3(WALL_FACE_X - 6.0, FLOOR_Y, LANE_Z)
	if player.paste_aim != null:
		player.paste_aim.paste_at(floor_point, Vector3.UP)
	_check(not grunt.wall_pinned and not _has_paper(grunt), "colado no chão, o ex-cartaz ficou sem o traço de papel")
	player.global_position = Vector3(0, FLOOR_Y, 40)
	player.reset_physics_interpolation()
	grunt.free()


func _open_tele_push() -> bool:
	var caster: Node = player.edits
	for i in caster.slots.size():
		if caster.slots[i].id == &"teleport":
			caster.cycle(i - caster.selected)
			return caster.try_cast() and player.paste_aim != null
	return false


func _check_2d() -> void:
	dimension.plane_origin = Vector3(0, 0, LANE_2D_Z)
	dimension.plane_axis = Vector3.RIGHT
	dimension.force_layer(1)
	var grunt := _spawn(GRUNT_SCENE, _start(LANE_2D_Z), 1)
	await physics_frame
	_throw(grunt, _start(LANE_2D_Z), Vector3.RIGHT * 9.0)
	var pinned: bool = await _wait_pinned(grunt, 1.0)
	var thickness := _thickness(grunt, NORMAL)
	_check(pinned and thickness > 0.25 and thickness < 0.45,
			"numa camada 2D, o cartaz amassa com espessura de 2D (%.3f)" % thickness)
	# O herói sai da camada 2D: o cartaz de lá descola (a volta reposicionaria o corpo no plano).
	dimension.force_layer(0)
	await physics_frame
	_check(not grunt.wall_pinned, "o herói saiu da camada 2D e o cartaz de lá descolou")
	grunt.free()
