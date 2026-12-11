extends SceneTree
## Tarefa 058: o desvio faz o capanga errar, e um corpo arremessado derruba os outros.

const START := Vector3(0, 300.02, 0)
const GRUNT := "res://scenes/enemies/enemy_grunt.tscn"

var hero: CharacterBody3D
var dimension: Node
var failed: bool = false
var spawned: Array[CharacterBody3D] = []


func _initialize() -> void:
	create_timer(120.0, true, false, true).timeout.connect(func() -> void:
		push_error("O teste do erro e do corpo arremessado excedeu 120 s.")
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
	box.size = Vector3(80, 1, 80)
	collider.shape = box
	pad.add_child(collider)
	pad.position.y = 299.5
	arena.add_child(pad)
	hero = arena.get_node(^"Player")
	hero.health.max_health = 100000.0
	hero.health.restore()
	dimension = root.get_node(^"Dimension")

	var landed := await _swing(&"")
	var perfect := await _swing(&"perfect")
	var prescience := await _swing(&"prescience")
	_check(perfect.travel >= landed.travel + 0.4 and prescience.travel >= landed.travel,
			"Passou do ponto: acertando %.2f m, perfeito %.2f m, Presciência %.2f m" % [landed.travel, perfect.travel, prescience.travel])
	await _hit_during_whiff()

	await _body_hit(false)
	await _corpse_hit()
	await _chain()
	await _launched_together()
	await _filtered()
	await _body_hit(true)
	load("res://scripts/enemies/enemy_grunt.gd").calm = false
	quit(1 if failed else 0)


func _clear() -> void:
	for enemy: CharacterBody3D in spawned:
		if is_instance_valid(enemy):
			enemy.free()
	spawned.clear()
	Input.action_release(&"prescience")
	hero.global_position = START
	hero.velocity = Vector3.ZERO
	hero.reset_physics_interpolation()
	hero.health.restore()
	(hero.get_node(^"CameraRig") as Node3D).rotation.y = 0.0


func _spawn(offset: Vector3, health: float = 10000.0) -> CharacterBody3D:
	var enemy := (load(GRUNT) as PackedScene).instantiate() as CharacterBody3D
	enemy.position = START + offset
	current_scene.add_child(enemy)
	enemy.health.max_health = health
	enemy.health.restore()
	spawned.append(enemy)
	return enemy


func _settle() -> void:
	await process_frame
	for tick in 16:
		await physics_frame


func _anim(enemy: Node) -> AnimationPlayer:
	return enemy.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer


# Golpe do capanga no herói: `mode` vazio acerta, "perfect" desvia com o dash na hora,
# "prescience" desvia segurando Ctrl.
func _swing(mode: StringName) -> Dictionary:
	_clear()
	var enemy := _spawn(Vector3.RIGHT * 1.4)
	await _settle()
	var visual := enemy.get_node(^"Visual") as Node3D
	visual.rotation.y = PI / 2.0
	enemy._pattern = enemy.stats.patterns[0]
	if mode == &"prescience":
		Input.action_press(&"prescience")
	var flashes := 0
	var body: MeshInstance3D = enemy._body
	var start := enemy.position
	var hero_hp: float = hero.health.current
	var first_attack: Resource = enemy.stats.patterns[0].attack
	# Calmo, o capanga larga o golpe no primeiro passo; aqui ele precisa atacar.
	load("res://scripts/enemies/enemy_grunt.gd").calm = false
	enemy._begin_attack()
	var hz := Engine.physics_ticks_per_second
	var dodged := false
	var continued := false
	var stagger_ticks := 0
	var stagger_clip := false
	var ended_at := -1
	var first_done := false
	var travel := 0.0
	var jump := 0.0
	var last_x := start.x
	for tick in 3 * hz:
		await physics_frame
		var runner: Node = enemy.get_node(^"AttackRunner")
		if mode == &"perfect" and not dodged:
			if runner._hitbox == null:
				# Dash "recém-iniciado" a cada passo da preparação: o contato do ativo é desvio perfeito.
				hero._dash_left = 0.2
				hero._dash_started_at = hero._clock
				hero._dash_direction = Vector3.ZERO
			else:
				# O dash tira o herói do caminho, como no jogo.
				hero._dash_direction = Vector3.BACK
				dodged = true
		if runner.is_attacking() and runner.current_attack != first_attack:
			continued = true
		jump = maxf(jump, absf(enemy.position.x - last_x))
		last_x = enemy.position.x
		if not first_done and (enemy.state != enemy.State.ATTACK or runner.current_attack != first_attack):
			# Mede no fim do primeiro golpe: acertando, a sequência segue e soma outros passos.
			first_done = true
			travel = enemy.position.x - start.x
		if ended_at < 0 and enemy.state != enemy.State.ATTACK:
			ended_at = tick
		if enemy.state == enemy.State.HITSTUN and enemy.staggered:
			stagger_ticks += 1
			stagger_clip = stagger_clip or _anim(enemy).assigned_animation == &"p/Idle_Shield_Break"
			if body.material_override == enemy.flash_material:
				flashes += 1
		if ended_at >= 0 and enemy.state in [enemy.State.CHASE, enemy.State.IDLE, enemy.State.RECOVER] and tick > ended_at + 2:
			break
	Input.action_release(&"prescience")
	load("res://scripts/enemies/enemy_grunt.gd").calm = true
	var whiff := mode != &""
	if not whiff:
		_check(hero.health.current < hero_hp, "O golpe sem desvio acertou o herói")
		return {"travel": absf(travel)}
	var expected: float = enemy.stats.whiff_stagger_time if mode == &"perfect" else enemy.stats.whiff_stumble_time
	_check(hero.health.current == hero_hp, "O herói desviou (%s)" % mode)
	_check(not continued, "Não emendou o resto da sequência (%s)" % mode)
	_check(absi(stagger_ticks - roundi(expected * hz)) <= 1,
			"Cambaleou %d passos, esperado %d (%s)" % [stagger_ticks, roundi(expected * hz), mode])
	_check(stagger_clip and flashes == 0, "Tocou o cambaleio sem lampejo (%s)" % mode)
	_check(enemy.state in [enemy.State.CHASE, enemy.State.IDLE], "Voltou a agir depois do erro (%s)" % mode)
	_check(jump < 0.1, "Sem tranco de posição no erro: maior passo %.3f m (%s)" % [jump, mode])
	if mode == &"prescience":
		var gap := Vector2(enemy.position.x - hero.position.x, enemy.position.z - hero.position.z).length()
		_check(gap >= 0.95, "Contra o herói parado, parou encostado a %.2f m" % gap)
	return {"travel": absf(travel)}


# Acertado no meio do golpe errado: vale a reação ao acerto, sem o cambaleio do erro depois.
func _hit_during_whiff() -> void:
	_clear()
	var enemy := _spawn(Vector3.RIGHT * 1.4)
	await _settle()
	(enemy.get_node(^"Visual") as Node3D).rotation.y = PI / 2.0
	enemy._pattern = enemy.stats.patterns[0]
	enemy._begin_attack()
	enemy._on_attack_dodged(enemy, true)
	_check(enemy._attack_missed, "O erro ficou marcado")
	_hit(enemy, "light_1")
	_check(enemy.state == enemy.State.HITSTUN and not enemy.staggered and not enemy._attack_missed,
			"O acerto trocou o erro pela reação normal")
	var hz := Engine.physics_ticks_per_second
	var staggered_later := false
	for tick in hz:
		await physics_frame
		staggered_later = staggered_later or enemy.staggered
	_check(not staggered_later, "O cambaleio do erro não veio depois do acerto")


func _hit(enemy: Node, id: String, across: float = 0.0) -> void:
	var attack: Resource = load("res://data/combat/%s.tres" % id)
	var hit: RefCounted = load("res://scripts/combat/hit_data.gd").new()
	hit.attack = attack
	hit.attacker = hero
	hit.damage = attack.damage
	hit.hitstun = attack.hitstun_frames / 60.0
	hit.layer = dimension.layer
	hit.knockback_world = Vector3(attack.knockback.z, attack.knockback.y, across)
	enemy.get_node(^"Hurtbox").receive_hit(hit)


func _speed(enemy: CharacterBody3D) -> float:
	return Vector2(enemy.velocity.x, enemy.velocity.z).length()


func _body_hit(on_plane: bool) -> void:
	_clear()
	var thrown := _spawn(Vector3.RIGHT * 1.4)
	var other := _spawn(Vector3.RIGHT * 2.9)
	await _settle()
	if on_plane:
		dimension.plane_axis = Vector3.RIGHT
		dimension.plane_origin = hero.global_position
		dimension.force_layer(1)
		for enemy: CharacterBody3D in spawned:
			enemy.get_node(^"PlaneLock").drag_to(1)
		await _settle()
	var label := " (2D)" if on_plane else ""
	var hp: float = other.health.current
	var start_z := other.position.z
	_hit(thrown, "heavy_1", 5.0 if on_plane else 0.0)
	var hz := Engine.physics_ticks_per_second
	var before := 0.0
	var ratio := -1.0
	var launched := false
	var knocked := false
	var drift := 0.0
	for tick in 2 * hz:
		var speed := _speed(thrown)
		await physics_frame
		drift = maxf(drift, maxf(absf(other.position.z - start_z), absf(thrown.position.z - start_z)))
		if ratio < 0.0 and other.health.current < hp:
			before = speed
			ratio = _speed(thrown) / maxf(speed, 0.001)
		launched = launched or other.state == other.State.LAUNCHED
		knocked = knocked or other.state == other.State.KNOCKDOWN
	_check(is_equal_approx(other.health.current, hp - thrown.stats.body_hit_damage),
			"O segundo levou %.1f de dano uma vez só%s" % [hp - other.health.current, label])
	_check(launched and knocked, "O segundo saiu do chão e caiu%s" % label)
	_check(ratio > 0.0 and ratio <= thrown.stats.body_hit_keep + 0.03,
			"O primeiro perdeu velocidade no contato: %.2f m/s, razão %.2f%s" % [before, ratio, label])
	if on_plane:
		_check(drift < 0.001, "Desvio máximo do plano: %.5f m" % drift)
		dimension.force_layer(0)
		await _settle()


func _corpse_hit() -> void:
	_clear()
	var thrown := _spawn(Vector3.RIGHT * 1.4, 1.0)
	var other := _spawn(Vector3.RIGHT * 2.9)
	await _settle()
	var hp: float = other.health.current
	_hit(thrown, "heavy_1")
	_check(thrown.state == thrown.State.DEAD, "O golpe final matou o primeiro")
	var launched := false
	for tick in 2 * Engine.physics_ticks_per_second:
		await physics_frame
		launched = launched or other.state == other.State.LAUNCHED
	_check(launched and other.health.current < hp, "O corpo empurrado derrubou o segundo")


func _chain() -> void:
	_clear()
	var first := _spawn(Vector3.RIGHT * 1.4)
	var line: Array[CharacterBody3D] = []
	for index in 5:
		line.append(_spawn(Vector3.RIGHT * (2.6 + 1.2 * index)))
	await _settle()
	_hit(first, "heavy_1")
	var fallen: Array[bool] = [false, false, false, false, false]
	for tick in 3 * Engine.physics_ticks_per_second:
		await physics_frame
		for index in line.size():
			fallen[index] = fallen[index] or line[index].state == line[index].State.LAUNCHED
	var count := fallen.count(true)
	var settled := true
	for enemy: CharacterBody3D in spawned:
		settled = settled and _speed(enemy) < 0.05
	_check(count >= 2 and not fallen[4], "A cadeia derrubou %d de 5 e parou antes do último (%s)" % [count, fallen])
	_check(settled, "Todos pararam depois da cadeia")


func _filtered() -> void:
	_clear()
	var thrown := _spawn(Vector3.RIGHT * 1.4)
	var other := _spawn(Vector3.RIGHT * 2.9)
	await _settle()
	# Exilado: noutra camada e desenhado no chão.
	other.get_node(^"PlaneLock").exile(1)
	var hp: float = other.health.current
	_hit(thrown, "heavy_1")
	for tick in 2 * Engine.physics_ticks_per_second:
		await physics_frame
	_check(other.health.current == hp and other.state != other.State.LAUNCHED, "O capanga exilado noutra camada não levou")
	spawned.erase(thrown)
	thrown.free()
	other.get_node(^"PlaneLock").recall()
	var wall_case := _spawn(Vector3.RIGHT * 1.4)
	await _settle()
	other.global_position = START + Vector3.RIGHT * 2.9
	other._poster_left = 5.0
	hp = other.health.current
	_hit(wall_case, "heavy_1")
	for tick in 2 * Engine.physics_ticks_per_second:
		await physics_frame
	_check(other.health.current == hp, "O capanga preso na parede não levou")
	other._poster_left = 0.0


# O mesmo pesado lança dois capangas lado a lado: os dois voam juntos e não se derrubam.
func _launched_together() -> void:
	_clear()
	var a := _spawn(Vector3(1.4, 0.0, -0.3))
	var b := _spawn(Vector3(1.4, 0.0, 0.3))
	await _settle()
	var hp_a: float = a.health.current
	var hp_b: float = b.health.current
	_hit(a, "heavy_1")
	_hit(b, "heavy_1")
	var damage: float = load("res://data/combat/heavy_1.tres").damage
	for tick in 2 * Engine.physics_ticks_per_second:
		await physics_frame
	_check(is_equal_approx(a.health.current, hp_a - damage) and is_equal_approx(b.health.current, hp_b - damage),
			"Lançados juntos, nenhum levou pancada de corpo do outro")
