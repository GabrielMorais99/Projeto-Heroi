extends SceneTree

const FRONT := Vector3.FORWARD
const ORIGIN := Vector3(0.0, 0.01, 0.0)

var player: CharacterBody3D
var band: Array[CharacterBody3D] = []
var behind: CharacterBody3D
var failed := false
var release_velocities: Dictionary[CharacterBody3D, Vector3] = {}
var release_frames: Dictionary[CharacterBody3D, int] = {}


func _initialize() -> void:
	create_timer(30.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	push_error("O teste do Estalo Apontado excedeu 30 s.")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	failed = failed or not condition


func _wait(seconds: float) -> void:
	await create_timer(seconds, false, true).timeout


func _box(center: Vector3, size: Vector3) -> void:
	var block := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	block.add_child(collider)
	block.position = center
	current_scene.add_child(block)


func _grunt(spot: Vector3) -> CharacterBody3D:
	var body := load("res://scenes/enemies/enemy_grunt.tscn").instantiate() as CharacterBody3D
	body.position = spot
	current_scene.add_child(body)
	body.set_physics_process(false)
	return body


func _cast() -> bool:
	var caster: Node = player.edits
	for index in caster.slots.size():
		if caster.slots[index].id == &"point_snap":
			caster.cycle(index - caster.selected)
			return caster.try_cast()
	return false


func _on_released(knockback: Vector3, _hitstun: float, body: CharacterBody3D) -> void:
	release_velocities[body] = knockback
	release_frames[body] = Engine.get_physics_frames()


func _run() -> void:
	var arena := Node3D.new()
	root.add_child(arena)
	current_scene = arena
	_box(Vector3.DOWN, Vector3(100, 2, 100))
	player = load("res://scenes/player/player.tscn").instantiate()
	player.position = ORIGIN
	arena.add_child(player)
	behind = _grunt(ORIGIN - FRONT * 15.0)
	var outside := _grunt(ORIGIN + FRONT * 15.0 + Vector3.RIGHT * 8.0)
	var distant := _grunt(ORIGIN + FRONT * 23.0)
	var immune := _grunt(ORIGIN + FRONT * 13.0)
	immune.get_node("EditTarget").immune_to_invert = true
	for x in [-2.0, 0.0, 2.0]:
		var body := _grunt(ORIGIN + FRONT * 15.0 + Vector3.RIGHT * x)
		body.get_node("EditTarget").released.connect(_on_released.bind(body))
		band.append(body)
	await physics_frame
	await physics_frame
	await _check_band([behind, outside, distant, immune])
	await _check_cancellation(immune)
	await _check_review_cases(immune)
	await _check_plane()
	quit(1 if failed else 0)


func _check_band(ignored: Array[CharacterBody3D]) -> void:
	_check(_cast(), "lançou no grupo a 15 m")
	await _wait(0.38)
	var heights: Dictionary[CharacterBody3D, float] = {}
	for body in band:
		heights[body] = body.global_position.y
		_check(heights[body] - ORIGIN.y >= 2.5 and body.get_node("EditTarget").frozen,
			"capanga subiu pelo menos 2,5 m em até 0,4 s")
	for body in ignored:
		_check(is_equal_approx(body.global_position.y, ORIGIN.y) and not body.get_node("EditTarget").frozen,
			"alvo fora da mira, fora do alcance ou imune ficou no chão")

	var victim := band[0]
	var hurtbox := victim.get_node("Hurtbox")
	var attack: Resource = player.move_set.ground_light
	var hit: RefCounted = load("res://scripts/combat/hit_data.gd").new()
	hit.attack = attack
	hit.attacker = player
	hit.knockback_world = Vector3.LEFT * 4.0
	hit.damage = 1.0
	hit.hitstun = 0.6
	var was_hit: bool = hurtbox.receive_hit(hit)
	player._on_attack_hit(attack, hurtbox)
	_check(was_hit and victim.velocity.is_zero_approx() and release_velocities.is_empty(),
		"golpe acertou sem soltar o impulso durante a suspensão")

	var drift: Dictionary[CharacterBody3D, float] = {}
	for _tick in roundi(1.25 * Engine.physics_ticks_per_second):
		await physics_frame
		for body in band:
			var previous: float = drift.get(body, 0.0)
			drift[body] = maxf(previous, absf(body.global_position.y - heights[body]))
	var before_slam: Dictionary[CharacterBody3D, float] = {}
	for body in band:
		_check(drift[body] < 0.1 and body.get_node("EditTarget").frozen,
			"altura ficou estável durante a suspensão")
		before_slam[body] = body.health.current
		body.set_physics_process(true)
	var landed: Dictionary[CharacterBody3D, int] = {}
	var deadline := Engine.get_physics_frames() + 90
	while landed.size() < band.size() and Engine.get_physics_frames() < deadline:
		await physics_frame
		for body in band:
			if not landed.has(body) and body.is_on_floor() and not body.get_node("EditTarget").frozen:
				landed[body] = Engine.get_physics_frames()
				_check(is_equal_approx(body.health.current, before_slam[body] - 14.0)
					and body.state == body.State.KNOCKDOWN, "pouso causou 14 de dano e derrubou o capanga")

	var velocity: Vector3 = release_velocities.get(victim, Vector3.ZERO)
	_check(velocity.is_equal_approx(Vector3(-4.0, -18.0, 0.0)), "soltou o impulso guardado junto com o da queda")
	var released_at := release_frames.values()
	_check(released_at.size() == band.size() and released_at.min() == released_at.max(),
		"todos começaram a cair no mesmo quadro")
	var touched_at := landed.values()
	var landing_gap := 1.0
	if touched_at.size() == band.size():
		landing_gap = float(touched_at.max() - touched_at.min()) / Engine.physics_ticks_per_second
	_check(landing_gap <= 0.15, "diferença de %.3f s entre o primeiro e o último pouso" % landing_gap)


func _check_cancellation(immune: CharacterBody3D) -> void:
	for body in band:
		body.set_physics_process(false)
		body.global_position = ORIGIN - FRONT * 17.0
	var caster: Node = player.edits
	var power: Resource = caster.slots[caster.selected]
	_check(not _cast() and is_zero_approx(caster.cooldown_left(power)),
		"sem alvo elegível, não lançou nem gastou recarga")

	immune.global_position = ORIGIN + FRONT * 15.0
	immune.get_node("EditTarget").immune_to_invert = false
	_box(Vector3(0, 2.6, -15), Vector3(3, 0.2, 3))
	await physics_frame
	var target := immune.get_node("EditTarget")
	_check(_cast(), "lançou com um alvo sob teto baixo")
	await _wait(0.10)
	var cancelled_at := immune.global_position
	_check(cancelled_at.y > ORIGIN.y and cancelled_at.y <= 0.61, "subida preservou folga sob o teto")
	target.clear_effects()
	_check(not target.frozen and is_zero_approx(target.pending_fall_damage), "limpeza soltou o alvo na hora")
	await _wait(1.9)
	_check(immune.global_position.is_equal_approx(cancelled_at) and not target.frozen
		and is_zero_approx(target.pending_fall_damage), "limpeza cancelou o tween e a queda agendada")


# Casos achados na revisão cruzada: lançador guardado, Pausa durante a suspensão,
# relançar no meio e capanga morrendo.
func _check_review_cases(leftover: CharacterBody3D) -> void:
	leftover.global_position = ORIGIN - FRONT * 40.0
	release_velocities.clear()
	release_frames.clear()
	for index in band.size():
		var body := band[index]
		body.set_physics_process(false)
		body.global_position = ORIGIN + FRONT * 15.0 + Vector3.RIGHT * (2.0 * index - 2.0)
		body.velocity = Vector3.ZERO
	var dying := _grunt(ORIGIN + FRONT * 10.0 + Vector3.RIGHT * 30.0)
	await physics_frame
	# Um capanga morrendo sozinho no cone não conta como alvo.
	for body in band:
		body.global_position.x += 40.0
	dying.global_position = ORIGIN + FRONT * 10.0
	dying.health.damage(dying.health.current)
	_check(is_instance_valid(dying) and not _cast(), "capanga morrendo não aceita o Estalo")
	if is_instance_valid(dying):
		dying.global_position = ORIGIN - FRONT * 30.0
	for body in band:
		body.global_position.x -= 40.0
	await physics_frame

	_check(_cast(), "lançou de novo no grupo")
	await _wait(0.3)
	var victim := band[0]
	var hit: RefCounted = load("res://scripts/combat/hit_data.gd").new()
	hit.attack = player.move_set.ground_light
	hit.attacker = player
	hit.knockback_world = Vector3.UP * 24.0
	hit.damage = 1.0
	hit.hitstun = 0.3
	victim.get_node("Hurtbox").receive_hit(hit)
	_check(not player.is_time_stopped() and not player.release_time()
		and victim.get_node("EditTarget").frozen, "suspensos não contam como tempo parado da Pausa")
	var heights: Array[float] = []
	for body in band:
		heights.append(body.global_position.y)
	await _wait(0.95)
	_check(not _cast(), "relançar só com o grupo já suspenso no cone não lança")
	var extra := _grunt(ORIGIN + FRONT * 12.0)
	extra.get_node("EditTarget").released.connect(_on_released.bind(extra))
	await physics_frame
	_check(_cast() and extra.get_node("EditTarget").frozen, "relançar pegou só o capanga novo")
	await _wait(0.2)
	var steady := true
	for index in band.size():
		steady = steady and absf(band[index].global_position.y - heights[index]) < 0.1
	_check(steady, "o grupo já suspenso não subiu de novo")
	await _wait(0.6)
	var first_group: Array = []
	for body in band:
		first_group.append(release_frames.get(body, -1))
	_check(not first_group.has(-1) and first_group.min() == first_group.max() and not release_frames.has(extra),
		"o primeiro grupo caiu junto, no prazo dele")
	var velocity: Vector3 = release_velocities.get(victim, Vector3.ZERO)
	_check(is_equal_approx(velocity.y, -18.0), "lançador guardado não segurou o alvo no ar (vy %.1f)" % velocity.y)
	await _wait(1.3)
	_check(release_frames.has(extra), "o capanga novo caiu no prazo do próprio estalo")
	# Sem física, o grupo não pousa: limpa o dano de queda pendente antes do próximo caso.
	for body in band:
		body.get_node("EditTarget").clear_effects()
	extra.queue_free()
	if is_instance_valid(dying):
		dying.queue_free()
	await _wait(0.3)


func _check_plane() -> void:
	var dimension := root.get_node("Dimension")
	dimension.plane_origin = Vector3.ZERO
	dimension.plane_axis = Vector3.RIGHT
	dimension.force_layer(1)
	var side := band[0]
	side.global_position = ORIGIN + Vector3.LEFT * 15.0
	behind.global_position = ORIGIN + Vector3.RIGHT * 15.0
	side.get_node("PlaneLock").move_to_layer(1)
	behind.get_node("PlaneLock").move_to_layer(1)
	player.face_target(side)
	var target := side.get_node("EditTarget")
	_check(_cast() and target.frozen and not behind.get_node("EditTarget").frozen,
		"no 2D, só suspendeu o lado para onde o herói olha")
	await _wait(0.1)
	var stopped_at := side.global_position
	target.freeze(0.15)
	await _wait(0.2)
	_check(side.global_position.is_equal_approx(stopped_at) and not target.frozen,
		"novo congelamento cancelou a subida e soltou no prazo da Pausa")
	await _wait(1.6)
	_check(is_zero_approx(target.pending_fall_damage),
		"o prazo original do Estalo não soltou um segundo impacto")
