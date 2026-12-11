extends SceneTree

var boss: CharacterBody3D
var player: CharacterBody3D
var dimension: Node
var life: Node
var failed: bool = false
var dodges: int = 0
var cuts: Array[StringName] = []


func _initialize() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	# A esquiva automática só vale com a Presciência (Ctrl) segurada: o teste a segura o tempo todo.
	Input.action_press("prescience")
	create_timer(120.0, true, false, true).timeout.connect(_on_timeout)
	_run.call_deferred()


func _on_timeout() -> void:
	push_error("O teste da Montadora excedeu 120 s.")
	quit(1)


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


func _check(condition: bool, measurement: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", measurement])
	failed = failed or not condition


func _hit(amount: float) -> bool:
	var hit := HitData.new()
	hit.attacker = player
	hit.layer = dimension.layer
	hit.damage = amount
	hit.knockback_world = Vector3.UP * 14.0
	hit.hitstun = 0.2
	return boss.get_node("Hurtbox").receive_hit(hit)


func _check_threshold(boundary: float, new_phase: int) -> void:
	var target: float = life.max_health * boundary
	life.damage(life.current - target - 0.1)
	_check(boss.phase == new_phase - 1, "%.1f PV antes da fase %d" % [life.current, new_phase])
	life.damage(0.2)
	_check(boss.phase == new_phase and not _hit(1.0), "fase %d com %.1f PV e invulnerável" % [boss.phase, life.current])
	await _wait(0.85)


func _check_combo_corte() -> void:
	boss._set_state(boss.State.CHASE)
	boss._chase(Vector3.UP * 2.0, 1.0 / 60.0)
	_check(boss.state == boss.State.CHASE and boss.action == boss.Action.NONE,
			"fase 1 espera o herói acima do alcance corpo a corpo")
	# Isola a sequência sorteada da IA para medir os três golpes pelos sinais reais.
	# Fora do alcance dos cortes: com a Presciência segurada, um corte desviado faz a chefe
	# largar o resto do combo (tarefa 058).
	player.global_position = boss.global_position + dimension.plane_axis * 6.0
	player.reset_physics_interpolation()
	boss.action = boss.Action.COMBO_CORTE
	boss._cut_index = 0
	boss._set_state(boss.State.WINDUP, boss.config.windup_time)
	var runner := boss.get_node("AttackRunner")
	var record := func(attack: AttackData) -> void: cuts.append(attack.id)
	runner.attack_started.connect(record)
	await _wait(2.0)
	runner.attack_started.disconnect(record)
	_check(cuts == [&"corte_1", &"corte_2", &"corte_3"], "golpes do combo %s" % str(cuts))


func _check_rush() -> void:
	var axis: Vector3 = dimension.plane_axis
	player.global_position = boss.global_position + axis * 7.0
	player.reset_physics_interpolation()
	var destination := player.global_position
	var line: MeshInstance3D = boss.get_node("Visual/RushLine")
	var elapsed := 0.0
	while not line.visible and elapsed < 2.0:
		await _wait(0.02)
		elapsed += 0.02
	_check(line.visible and boss.action == boss.Action.INVESTIDA, "linha no chão antes da investida")
	var start := boss.global_position
	await _wait(0.35)
	_check(line.visible and absf((boss.global_position - start).dot(axis)) < 0.05, "aviso de pelo menos 0,35 s")
	for tick in range(60):
		await physics_frame
		if boss._rush_left <= 0.0:
			break
	var distance := (boss.global_position - start).dot(axis)
	_check(boss._rush_left <= 0.0 and distance <= 10.01 and (boss.global_position - destination).dot(axis) > 0.0,
			"investida de %.2f m passou pelo alvo" % distance)
	var target := _make_target(boss.global_position + axis * 0.6 + Vector3.UP, Vector3.ONE)
	var hits: Array[HitData] = []
	target.hit_received.connect(func(hit: HitData) -> void: hits.append(hit))
	var ended := boss.get_node("AttackRunner").get("_hitbox") == null
	await _wait(0.1)
	_check(ended and hits.is_empty(), "alvo que entrou após a parada recebeu %d acertos" % hits.size())
	target.free()


func _make_target(center: Vector3, size: Vector3) -> Hurtbox:
	var target := Hurtbox.new()
	target.layer = dimension.layer
	target.collision_layer = 4
	target.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	target.add_child(collision)
	current_scene.add_child(target)
	target.global_position = center
	return target


func _check_volley() -> void:
	# O alvo largo intercepta os dois recortes mesmo com as origens afastadas.
	var target := _make_target(boss.global_position + Vector3.UP * 0.5, Vector3(5, 1, 5))
	var shot_ids: Array[int] = []
	var hits: Array[HitData] = []
	target.hit_received.connect(func(hit: HitData) -> void:
		if hit.attacker.get_instance_id() in shot_ids:
			hits.append(hit)
	)
	boss._set_state(boss.State.CHASE)
	boss._chase(Vector3.UP * 2.0, 1.0 / 60.0)
	_check(boss.action == boss.Action.RECORTE, "fase 2 escolheu recorte contra o herói elevado")
	var previous := boss.get_children()
	boss._begin_attack()
	var offsets: Array[float] = []
	for node: Node in boss.get_children():
		if node is Area3D and node not in previous:
			shot_ids.append(node.get_instance_id())
			offsets.append((node.global_position - boss.global_position).dot(dimension.plane_axis))
	offsets.sort()
	_check(offsets.size() == 2 and is_equal_approx(offsets[0], -0.9) and is_equal_approx(offsets[1], 0.9),
			"origens dos recortes no plano %s" % str(offsets))
	var look := boss.get_node("Visual/Model/Look")
	_check(look._current == &"p/OverhandThrow", "recorte começou o arremesso (%s)" % look._current)
	await _wait(0.1)
	_check(look._current == &"p/OverhandThrow" and boss.state == boss.State.RECOVER,
			"arremesso segue na recuperação (%s)" % look._current)
	_check(hits.size() == 1, "um disparo duplo causou %d acerto(s) no mesmo alvo" % hits.size())
	target.free()


func _check_projectile_wall() -> void:
	var box: CSGBox3D = current_scene.get_node("MidBox")
	var edge := box.global_position.x + box.size.x * 0.5
	var shot: Area3D = load("res://scripts/combat/projectile.gd").new()
	current_scene.add_child(shot)
	var origin := Vector3(edge + 3.0, boss.config.projectile.size.y * 0.5 + 0.03, box.global_position.z)
	shot.launch(origin, Vector3.LEFT, dimension.layer, boss.config.projectile)
	await _wait(0.1)
	var approached := is_instance_valid(shot) and shot.global_position.x < origin.x and shot.global_position.x > edge
	await _wait(0.25)
	_check(approached and not is_instance_valid(shot), "recorte percorreu o chão e sumiu ao atingir a caixa")


func _check_projectiles() -> void:
	var shots: Array[Node3D] = []
	var elapsed := 0.0
	while shots.is_empty() and elapsed < 1.5:
		await _wait(0.02)
		elapsed += 0.02
		for node: Node in boss.get_children():
			if node is Area3D and node != boss.get_node("Hurtbox"):
				shots.append(node as Node3D)
	_check(shots.size() == 2, "%d recortes disparados" % shots.size())
	if shots.size() == 2:
		var axis: Vector3 = dimension.plane_axis
		var first := -shots[0].global_basis.z.dot(axis)
		var second := -shots[1].global_basis.z.dot(axis)
		_check(first * second < -0.99 and shots[0].layer == 4 and shots[1].layer == 4,
				"projéteis opostos na Silhueta")
		await _wait(0.3)
		var incoming := shots[0]
		if shots[1].global_position.distance_to(player.global_position) < incoming.global_position.distance_to(player.global_position):
			incoming = shots[1]
		var trust := root.get_node("Trust")
		trust.add(60.0 - trust.value, &"teste")
		# Este trecho mede uma Pausa de 1,2 s; nos dados do jogo ela dura mais.
		player.edits.slots[player.edits.selected].set(&"duration", 1.2)
		_check(player.edits.try_cast(), "Pausa lançada no caminho do recorte")
		var frozen_position := incoming.global_position
		await _wait(0.4)
		_check(is_instance_valid(incoming) and incoming.global_position.is_equal_approx(frozen_position),
				"recorte imóvel durante a Pausa")
		var before := dodges
		await _wait(1.8)
		_check(dodges > before, "Presciência desviou do recorte")


func _run() -> void:
	await physics_frame
	if not current_scene:
		await scene_changed
	current_scene.get_node("EnemySpawner").free()
	current_scene.get_node("IntruderSpawner").free()
	var spawner := current_scene.get_node("BossSpawner")
	boss = get_first_node_in_group(&"boss") as CharacterBody3D
	player = current_scene.get_node("Player")
	player.prescience_dodged.connect(func(_perfect: bool) -> void: dodges += 1)
	dimension = root.get_node("Dimension")
	life = boss.get_node("Health")
	await _wait(0.15)
	_check(not boss.visible, "oculta no Real")
	dimension.request_shift_to(3, player.global_position, Vector3.RIGHT)
	var elapsed := 0.0
	while not boss.visible and elapsed < 1.3:
		await physics_frame
		elapsed += Engine.time_scale / Engine.physics_ticks_per_second
	_check(boss.visible and elapsed <= 1.3 and boss.get_node("Hurtbox").layer == 3,
			"entrada em Pop após %.2f s" % elapsed)
	boss._set_state(boss.State.RECOVER, 0.3)
	var spot := boss.global_position
	for home: int in [4, 3]:
		dimension.force_layer(home)
		_check(boss.visible and boss.get_node("Hurtbox").layer == home and boss._tear == null
				and boss.state == boss.State.RECOVER and is_equal_approx(boss._state_left, 0.3)
				and boss.global_position.is_equal_approx(spot), "troca imediata para %d preserva a recuperação" % home)
	boss.global_position = player.global_position + dimension.plane_axis * 12.0
	dimension.force_layer(4)
	_check(boss.visible and boss.global_position.distance_to(player.global_position) <= 8.0
			and boss.state == boss.State.RECOVER, "troca de camada reposicionou a chefe distante")
	dimension.force_layer(1)
	_check(not boss.visible and not _hit(1.0), "oculta na camada 1")
	dimension.force_layer(3)
	await _wait(0.5)
	dimension.force_layer(4)
	await _wait(0.55)
	_check(not boss.visible, "o rasgo de Pop foi cancelado")
	await _wait(0.5)
	_check(boss.visible and boss.get_node("Hurtbox").layer == 4, "entrada na Silhueta")

	var edit := boss.get_node("EditTarget")
	var runner := boss.get_node("AttackRunner")
	boss.action = boss.Action.COMBO_CORTE
	boss._begin_attack()
	runner.process_attack(1.0 / 60.0, true)
	_check(runner._hitbox != null, "corte ativo antes da Pausa")
	edit.invert(0.3, 10.0)
	edit.freeze(1.2)
	_check(edit.gravity_scale == 1.0 and edit.frozen, "imune a Inverter e afetada por Pausa")
	player.global_position = boss.global_position - player.facing_direction * 1.1
	player.reset_physics_interpolation()
	await _press(&"attack_light")
	await _wait(0.15)
	_check(runner._hitbox == null and boss.state == boss.State.RECOVER,
			"Pausa cancelou o corte e suspendeu o tempo de recuperação")
	await _press(&"attack_light")
	await _wait(0.2)
	_check(life.current < life.max_health and player.combo_count >= 2, "combo %d, vida %.0f" % [player.combo_count, life.current])
	await _wait(0.3)
	_check(not edit.frozen, "Pausa de 1,2 s já terminou após metade da duração")
	_hit(1.0)
	_check(not boss.is_stunned(), "armadura absorveu o lançamento")
	_hit(30.0)
	_check(boss.state == boss.State.HITSTUN and is_equal_approx(boss._state_left, 0.4), "flinch de 0,4 s")

	await _check_combo_corte()
	await _check_rush()
	player.global_position = boss.global_position - Vector3.RIGHT * 12.0
	player.reset_physics_interpolation()
	await _check_threshold(0.66, 2)
	await _check_projectiles()
	await _check_volley()
	await _check_projectile_wall()
	_hit(30.0)
	_check(boss.state == boss.State.HITSTUN, "fase 2 ainda resiste ao lançamento")
	await _check_threshold(0.33, 3)
	_hit(1.0)
	_check(boss.state == boss.State.LAUNCHED, "lançamento na fase 3")

	dimension.force_layer(0)
	var timer: Timer = boss.get_node("PullTimer")
	await _wait(timer.time_left + 0.1)
	_check(dimension.layer == 0 and boss.action == boss.Action.CORTE_SECO, "aviso no Real antes do puxão")
	var hp: float = player.health.current
	player.health.current = 0.0
	await _wait(boss.config.pull_warning)
	_check(dimension.layer == 0 and boss.action == boss.Action.NONE and timer.time_left > boss.config.pull_warning,
			"aviso vencido com o herói morto foi limpo e reiniciou a recarga")
	player.health.current = hp
	await _wait(timer.time_left + 0.05)
	_check(dimension.layer == 0 and boss.action == boss.Action.CORTE_SECO, "novo aviso completo antes de puxar")
	await _wait(boss.config.pull_warning)
	_check(dimension.layer == 4 and not boss.visible, "puxão para o rasgo na última camada-lar")
	await _wait(boss.breach_delay + 0.05)
	_check(boss.visible and (boss.global_position - player.global_position).dot(player.facing_direction) < 0.0,
			"chefe atravessou atrás do herói")

	dimension.force_layer(1)
	await _wait(timer.time_left + 0.1)
	_check(boss.action == boss.Action.CORTE_SECO, "segundo aviso")
	await _press(&"dimension_shift")
	await _wait(0.12)
	_check(dimension.layer == 0, "estalo durante o aviso levou o herói ao Real")
	await _wait(boss.config.pull_warning + 0.1)
	_check(dimension.layer == 0 and not boss.visible, "troca durante o aviso evitou o puxão")

	dimension.force_layer(4)
	await _wait(boss.breach_delay + 0.05)
	var trust := root.get_node("Trust")
	trust.value = 35.0
	life.damage(life.current)
	_check(is_equal_approx(trust.value, 50.0), "derrota concedeu exatamente 15 de Confiança")
	await _wait(19.8)
	_check(spawner.get_child_count() == 0, "sem respawn antes de 20 s")
	await _wait(0.35)
	var replacement := get_first_node_in_group(&"boss") as CharacterBody3D
	_check(is_instance_valid(replacement) and replacement.phase == 1, "respawn na fase 1")
	await _wait(1.1)
	_check(is_instance_valid(replacement) and replacement.visible, "respawn abriu rasgo na camada atual")
	_check(is_equal_approx(Engine.time_scale, 1.0), "escala de tempo %.2f" % Engine.time_scale)
	quit(1 if failed else 0)
