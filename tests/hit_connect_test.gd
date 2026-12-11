extends SceneTree
## Mede o golpe pela entrada, pela área que acertou e pela pose entregue ao modelo.

const START := Vector3(0, 300.02, 0)
const LIGHT := &"attack_light"
const HEAVY := &"attack_heavy"

var hero: CharacterBody3D
var runner: Node
var camera: Camera3D
var enemies: Array[CharacterBody3D] = []
var hits: Array[StringName] = []
var victims: Array[Node] = []
var failed: bool = false
var camera_cosine: float
var skeleton: Skeleton3D
var hips: int
var head: int
var pose_before: Basis
var hips_before: Basis
var bend: float
var frozen_bend: float


func _initialize() -> void:
	create_timer(90.0, true, false, true).timeout.connect(func() -> void:
		push_error("O teste de conexão dos golpes excedeu 90 s.")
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
	runner = hero.get_node(^"AttackRunner")
	camera = hero.get_node(^"CameraRig/SpringArm3D/Camera3D")
	hero.connect(&"attack_hit", _on_hit)
	await _reach_and_turn()
	await _selection()
	await _free_motion()
	await _chain()
	await _contact(LIGHT, 8.0)
	await _contact(HEAVY, 18.0)
	await _contact(LIGHT, 8.0, true)
	await _plane()
	load("res://scripts/enemies/enemy_grunt.gd").calm = false
	quit(1 if failed else 0)


func _reset() -> void:
	while runner.is_attacking() or Engine.time_scale == 0.0:
		await physics_frame
	for enemy in enemies:
		enemy.free()
	enemies.clear()
	Input.action_release(&"move_right")
	hero.global_position = START
	hero.velocity = Vector3.ZERO
	hero.reset_physics_interpolation()
	(hero.get_node(^"Visual") as Node3D).rotation.y = 0.0
	(hero.get_node(^"CameraRig") as Node3D).rotation.y = 0.0
	hits.clear()
	victims.clear()
	for tick in 15:
		await physics_frame


func _spawn(offset: Vector3) -> CharacterBody3D:
	var enemy := (load("res://scenes/enemies/enemy_grunt.tscn") as PackedScene).instantiate() as CharacterBody3D
	enemy.position = hero.global_position + offset
	current_scene.add_child(enemy)
	enemy.health.max_health = 10000.0
	enemy.health.restore()
	enemies.append(enemy)
	return enemy


func _tap(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _active() -> void:
	for tick in 120:
		await physics_frame
		if runner.just_activated:
			return
	_check(false, "O golpe chegou ao primeiro quadro ativo")


func _finish() -> void:
	while runner.is_attacking() or Engine.time_scale == 0.0:
		await physics_frame


func _flat(end: Vector3, start: Vector3) -> Vector3:
	return (end - start).slide(Vector3.UP)


func _on_hit(attack: Resource, target: Node) -> void:
	hits.append(attack.id)
	victims.append(target.get_parent())


func _sample_contact_camera(_attack: Resource, target: Node3D) -> void:
	var direction := _flat(target.global_position, hero.global_position)
	await process_frame
	# process_frame abre o quadro; o timer de duração zero vence depois do _process da câmera.
	await create_timer(0.0, true, false, true).timeout
	var screen := Vector2(direction.dot(camera.global_basis.x), direction.dot(camera.global_basis.y))
	camera_cosine = Vector2(camera.h_offset, camera.v_offset).normalized().dot(screen.normalized())


func _reach_and_turn() -> void:
	await _reset()
	var enemy := _spawn(Vector3.FORWARD * 2.6)
	_tap(LIGHT)
	await _active()
	var gap := _flat(enemy.global_position, hero.global_position).length()
	_check(absf(gap - 1.1) <= 0.15, "Folga no primeiro quadro ativo: %.3f m" % gap)
	await _finish()
	_check(victims.has(enemy), "O leve alcança o capanga a 2,6 m")

	await _reset()
	enemy = _spawn((Vector3.RIGHT + Vector3.FORWARD).normalized() * 2.6)
	_tap(LIGHT)
	await physics_frame
	var facing: Vector3 = hero.facing_direction
	var first := rad_to_deg(facing.angle_to(Vector3.FORWARD))
	_check(first > 0.0 and first < 22.5, "Primeiro passo do giro de 45°: %.2f°" % first)
	await _active()
	facing = hero.facing_direction
	var error := rad_to_deg(facing.angle_to(_flat(enemy.global_position, hero.global_position)))
	await _finish()
	_check(error < 8.0 and victims.has(enemy), "Chute diagonal acertou com erro de %.2f°" % error)


func _selection() -> void:
	await _reset()
	var left := _spawn(Vector3.LEFT * 2.4)
	var right := _spawn(Vector3.RIGHT * 2.4)
	Input.action_press(&"move_right")
	_tap(LIGHT)
	await _active()
	Input.action_release(&"move_right")
	await _finish()
	_check(victims.has(right) and not victims.has(left), "Direcional para a direita escolheu o capanga desse lado")
	for distance: float in [1.5, 3.0]:
		await _reset()
		var rear := _spawn(Vector3.BACK * distance)
		_tap(LIGHT)
		await _active()
		var facing: Vector3 = hero.facing_direction
		await _finish()
		if distance < 2.0:
			_check(victims.has(rear), "Sem direcional, acertou o capanga logo atrás")
		else:
			_check(hits.is_empty() and facing.dot(Vector3.FORWARD) > 0.99, "Ignorou o capanga a 3 m atrás")


func _free_motion() -> void:
	var start: Vector3
	var travel: float
	for distance: float in [4.0, 5.0]:
		await _reset()
		_spawn(Vector3.FORWARD * distance)
		start = hero.global_position
		_tap(LIGHT)
		await _active()
		travel = _flat(hero.global_position, start).length()
		await _finish()
		_check(absf(travel - 0.35) <= 0.05 and hits.is_empty(),
				"Capanga a %.1f m, avanço fora do alcance: %.3f m" % [distance, travel])

	await _reset()
	var escaping := _spawn(Vector3.FORWARD * 2.6)
	start = hero.global_position
	_tap(LIGHT)
	await physics_frame
	escaping.global_position += Vector3.FORWARD * 1.5
	await _finish()
	travel = _flat(hero.global_position, start).length()
	_check(travel <= 1.55 and hits.is_empty(), "Alvo escapou do passo inicial: %.3f m" % travel)

	await _reset()
	start = hero.global_position
	hero.velocity = Vector3.FORWARD * 8.0
	_tap(LIGHT)
	await _active()
	var stopped := false
	while runner.is_attacking():
		stopped = stopped or _flat(hero.velocity, Vector3.ZERO).is_zero_approx()
		await physics_frame
	travel = _flat(hero.global_position, start).length()
	_check(stopped and travel >= 0.6 and travel <= 1.0, "O golpe freou a corrida em %.3f m" % travel)


func _chain() -> void:
	await _reset()
	_spawn(Vector3.FORWARD * 2.4)
	_tap(LIGHT)
	for link in 2:
		await _active()
		while runner.is_attacking() and not runner.can_cancel():
			await physics_frame
		_tap(LIGHT)
	await _active()
	await _finish()
	_tap(HEAVY)
	await _active()
	await _finish()
	_check(hits == [&"light_1", &"light_2", &"light_3", &"heavy_1"], "Acertos da sequência: %s" % [hits])


func _sample_base() -> void:
	hips_before = skeleton.get_bone_global_pose(hips).basis.orthonormalized()
	pose_before = skeleton.get_bone_global_pose(head).basis.orthonormalized()


func _sample_final() -> void:
	# Compara a orientação da cabeça relativa aos quadris antes e depois do modificador,
	# no mesmo ciclo do esqueleto. Assim o clipe de reação não entra na medida.
	var hips_after := skeleton.get_bone_global_pose(hips).basis.orthonormalized()
	var head_after := skeleton.get_bone_global_pose(head).basis.orthonormalized()
	var change := hips_before * hips_after.inverse() * head_after * pose_before.inverse()
	var world := skeleton.global_basis.orthonormalized()
	var up_after := world * change * world.inverse() * Vector3.UP
	bend = rad_to_deg(atan2(up_after.dot(Vector3.RIGHT), up_after.y))
	if Engine.time_scale == 0.0 and is_nan(frozen_bend):
		frozen_bend = bend


func _contact(action: StringName, minimum: float, freeze_after_hit: bool = false) -> void:
	await _reset()
	var enemy := _spawn(Vector3.RIGHT * 2.6)
	var look := enemy.get_node(^"Visual/Model/Look") as Node3D
	var base := look.position
	skeleton = look.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	hips = skeleton.find_bone("Hips")
	head = skeleton.find_bone("Head")
	var fit := skeleton.get_node(^"HipsFit") as SkeletonModifier3D
	fit.modification_processed.connect(_sample_base)
	skeleton.skeleton_updated.connect(_sample_final)
	frozen_bend = NAN
	hero.connect(&"attack_hit", _sample_contact_camera, CONNECT_ONE_SHOT)
	camera_cosine = -1.0
	Input.action_press(&"move_right")
	_tap(action)
	await _active()
	Input.action_release(&"move_right")
	var shook := false
	var last_offset := Vector3.ZERO
	var varied := false
	var deadline := Time.get_ticks_msec() + 2000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if Engine.time_scale == 0.0:
			var offset := look.position - base
			if not last_offset.is_zero_approx() and not offset.is_equal_approx(last_offset):
				varied = true
			last_offset = offset
			shook = shook or not offset.is_zero_approx()
		elif not hits.is_empty():
			break
	_check(frozen_bend >= minimum, "Dobra no congelamento de %s: %.2f°" % [action, frozen_bend])
	_check(shook and varied, "O deslocamento do visual variou durante o congelamento")
	_check(camera_cosine > 0.8, "Direção da câmera no contato: cosseno %.3f" % camera_cosine)
	if freeze_after_hit:
		var edit := enemy.get_node(^"EditTarget")
		edit.freeze(1.0)
		var held := bend
		await create_timer(0.3).timeout
		_check(edit.frozen and held >= minimum and absf(bend - held) < 0.1,
				"Parar o Tempo conservou a dobra por 0,3 s: %.2f° → %.2f°" % [held, bend])
		edit.unfreeze()
	await create_timer(0.6).timeout
	_check(absf(bend) < 2.0 and look.position == base, "A mola assentou e o visual voltou à base")
	fit.modification_processed.disconnect(_sample_base)
	skeleton.skeleton_updated.disconnect(_sample_final)


func _plane() -> void:
	await _reset()
	var dimension := root.get_node(^"Dimension")
	dimension.plane_origin = hero.global_position
	dimension.plane_axis = Vector3.RIGHT
	var enemy := _spawn(Vector3.RIGHT * 2.5)
	dimension.force_layer(1)
	enemy.get_node(^"PlaneLock").drag_to(1)
	_tap(LIGHT)
	await _active()
	var drift := absf(hero.global_position.z - START.z)
	await _finish()
	_check(victims.has(enemy) and drift < 0.001, "Chute no plano 2D: desvio %.5f m" % drift)
	dimension.force_layer(0)
