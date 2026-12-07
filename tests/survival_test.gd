extends SceneTree

# Tarefa 024: rounds de sobrevivência pela cidade.

var _fails: int = 0
var _cleared: Array = []
var _over: Array = []


func _check(ok: bool, label: String) -> void:
	print("%s | %s" % ["OK" if ok else "FALHOU", label])
	if not ok:
		_fails += 1


func _wait_until(condition: Callable, seconds: float) -> bool:
	var start := Time.get_ticks_msec()
	while not condition.call():
		if Time.get_ticks_msec() - start > seconds * 1000.0:
			return false
		await process_frame
	return true


# Derruba todo mundo do round, leva após leva, até o diretor sair da luta.
func _win_round(director: Node) -> void:
	var start := Time.get_ticks_msec()
	while director.phase == 2 and Time.get_ticks_msec() - start < 20000:
		for enemy in director.living().duplicate():
			enemy.get_node("Health").damage(99999.0)
		await process_frame


func _initialize() -> void:
	var main: Node = load("res://scenes/survival.tscn").instantiate()
	var director: Node = main.get_node("SurvivalDirector")
	director.record_path = ""
	var data: Resource = director.data
	data.warning_time = 0.3
	data.break_time = 0.3
	data.travel_time = 30.0
	data.squad_interval = 0.1
	root.add_child(main)
	current_scene = main
	director.round_cleared.connect(func(number: int, grade: int) -> void: _cleared.append([number, grade]))
	director.game_over.connect(func(result: Dictionary) -> void: _over.append(result))
	await create_timer(0.1).timeout
	var player = get_first_node_in_group(&"player")
	var health: Node = player.get_node("Health")
	# Modo treino: ninguém bate no herói enquanto o teste confere as regras.
	load("res://scripts/enemies/enemy_grunt.gd").calm = true

	_check(not main.has_node("EnemySpawner") and not main.has_node("BossSpawner"), "spawners da cena de treino removidos")
	_check(get_nodes_in_group(&"enemies").is_empty(), "nenhum inimigo antes do round 1")
	_check(director.round_number == 1 and director.district == data.districts[0], "round 1 começa na praça")

	_check(await _wait_until(func() -> bool: return director.phase == 2 and not director.living().is_empty(), 5.0), "round 1 começa sozinho depois do aviso")
	var limit: int = director.max_alive_for(1)
	_check(director.living().size() <= limit, "vivos (%d) dentro do limite (%d)" % [director.living().size(), limit])
	var first = director.living()[0]
	_check(first.hunting, "inimigo nasce em caça")
	var gap: float = (first.global_position - player.global_position).length()
	_check(gap >= 2.5 and gap <= data.spawn_max + 3.0, "nasce perto do herói (%.1f m)" % gap)
	_check(director.remaining() >= director.living().size(), "letreiro conta vivos e fila (%d)" % director.remaining())

	health.damage(60.0)
	var hurt: float = health.current
	await _win_round(director)
	_check(_cleared.size() == 1 and _cleared[0][0] == 1, "round 1 vencido")
	_check(health.current > hurt, "nota de estilo vira vida (%.0f -> %.0f)" % [hurt, health.current])
	_check(director.round_number == 2 and director.district != data.districts[0], "round 2 em outro lugar (%s)" % director.district.title)

	# Round 2: só começa quando o herói chega ao lugar.
	await _wait_until(func() -> bool: return director.phase == 1, 3.0)
	_check(director.phase == 1 and director.living().is_empty(), "round 2 espera o herói chegar")
	player.global_position = director.district.anchor + Vector3.UP * 0.5
	player.reset_physics_interpolation()
	_check(await _wait_until(func() -> bool: return director.phase == 2 and not director.living().is_empty(), 3.0), "round 2 começa quando o herói chega")

	# Exilado esquecido longe: marcador aparece no HUD e Exílio puxa de volta de qualquer distância.
	while director.remaining() > 1:
		for enemy in director.living().duplicate():
			if director.remaining() <= 1:
				break
			enemy.get_node("Health").damage(99999.0)
		await process_frame
	await _wait_until(func() -> bool: return director.living().size() == 1, 3.0)
	var straggler = director.living()[0]
	var straggler_lock = straggler.get_node("PlaneLock")
	player.banish_target(straggler_lock)
	straggler.global_position = player.global_position + Vector3(32.0, 0.0, 0.0)
	straggler.reset_physics_interpolation()
	await process_frame
	await process_frame
	var panel = director.get_node("SurvivalLayer").get_child(0)
	_check(director.exiled_living().size() == 1, "exilado restante contabilizado no round")
	_check(panel.is_marker_active() and panel.marker_label() == "EXILADO", "marcador EXILADO aparece quando só sobra exilado")
	var banish: Resource = load("res://data/edits/banish.tres")
	_check(banish.display_label(player) == "Puxar Exílio", "rótulo do Exílio indica retorno global")
	banish.execute(player)
	await process_frame
	await process_frame
	var pulled_gap: float = (straggler.global_position - player.global_position).length()
	_check(not straggler_lock.is_drawn() and straggler_lock.is_with_hero(), "Exílio traz de volta o exilado distante")
	_check(pulled_gap <= 10.0, "exilado distante é puxado para perto do herói (%.1f m)" % pulled_gap)
	_check(not panel.is_marker_active(), "marcador EXILADO some após retorno")

	# Duelo no Modo Desenho: inimigo 3D não acerta o herói; exilado acordado acerta (e Presciência desvia).
	var runner = straggler.get_node("AttackRunner")
	straggler.global_position = player.global_position + Vector3(0.0, 0.0, 1.0)
	straggler.get_node("Visual").rotation.y = 0.0
	straggler.reset_physics_interpolation()
	player.call(&"_set_paper", true)
	health.restore()
	var hp_3d: float = health.current
	runner.start_attack(straggler.stats.attack)
	for _f in 25:
		runner.process_attack(1.0 / 60.0, true)
		await physics_frame
	_check(health.current == hp_3d, "em Modo Desenho, golpe de inimigo 3D não acerta o herói")

	player.banish_target(straggler_lock)
	straggler_lock.wake()
	var hp_paper: float = health.current
	runner.start_attack(straggler.stats.attack)
	for _f in 25:
		runner.process_attack(1.0 / 60.0, true)
		await physics_frame
	_check(health.current < hp_paper, "em Modo Desenho, golpe de exilado acordado acerta o herói (%.0f -> %.0f)" % [hp_paper, health.current])

	var paper_dodges: Array[int] = [0]
	var dodge_cb := func(_perfect: bool) -> void: paper_dodges[0] += 1
	player.prescience_dodged.connect(dodge_cb)
	var hp_dodge: float = health.current
	var press := InputEventAction.new()
	press.action = &"prescience"
	press.pressed = true
	Input.parse_input_event(press)
	runner.start_attack(straggler.stats.attack)
	for _f in 25:
		runner.process_attack(1.0 / 60.0, true)
		await physics_frame
	var release := InputEventAction.new()
	release.action = &"prescience"
	release.pressed = false
	Input.parse_input_event(release)
	player.prescience_dodged.disconnect(dodge_cb)
	_check(paper_dodges[0] > 0 and health.current == hp_dodge, "Presciência (Ctrl) desvia do golpe do exilado acordado no Modo Desenho")
	player.call(&"_set_paper", false)
	await _win_round(director)

	# Rounds 3 e 4 por tempo esgotado (a Produção vem até o herói).
	data.travel_time = 0.2
	for number: int in [3, 4]:
		await _wait_until(func() -> bool: return director.phase == 2 and not director.living().is_empty(), 5.0)
		await _win_round(director)
	_check(_cleared.size() == 4, "quatro rounds vencidos (%d)" % _cleared.size())

	# Round 5: chefe, na arena dela.
	_check(director.is_boss_round(5) and director.district.boss_arena, "round 5 é de chefe, em %s" % director.district.title)
	await _wait_until(func() -> bool: return director.phase == 2 and not director.living().is_empty(), 5.0)
	_check(get_first_node_in_group(&"boss") != null, "a chefe nasce no round 5")

	# O herói cai: fim de transmissão.
	health.damage(99999.0)
	await process_frame
	await process_frame
	_check(_over.size() == 1 and _over[0][&"round"] == 4, "fim de jogo com 4 rounds vencidos")
	_check(director.phase == 3 and director.living().is_empty(), "inimigos saem de cena no fim")
	_check(get_nodes_in_group(&"enemies").is_empty(), "nenhum inimigo sobra na cena")

	director.restart()
	_check(director.round_number == 1 and director.phase == 0 and director.defeated == 0, "recomeça do round 1")
	_check(await _wait_until(func() -> bool: return not health.is_dead(), 3.0), "herói volta com vida")
	load("res://scripts/enemies/enemy_grunt.gd").calm = false
	quit(1 if _fails > 0 else 0)
