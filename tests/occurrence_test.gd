extends SceneTree

# Tarefa 043: ocorrências dos rounds e telão de plantão.

var _fails: int = 0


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


func _initialize() -> void:
	var main: Node = load("res://scenes/survival.tscn").instantiate()
	var director: Node = main.get_node("SurvivalDirector")
	director.record_path = ""
	var data: Resource = director.data
	data.warning_time = 0.3
	data.break_time = 0.3
	data.squad_interval = 0.1
	var announced: Array = []
	director.occurrence_announced.connect(func(number: int, occurrence: Resource, _district: Resource) -> void:
		announced.append([number, occurrence]))
	root.add_child(main)
	current_scene = main
	await create_timer(0.1).timeout
	load("res://scripts/enemies/enemy_grunt.gd").calm = true

	# 1. O round 1 já nasce com um caso que serve à praça.
	var first: Resource = director.occurrence
	_check(first != null and first.fits(1, false, director.district.title), "round 1 tem ocorrência que serve ao lugar")
	_check(first != null and director.headline() == first.title_for(director.district.title) and director.headline().contains(director.district.title),
			"a manchete leva o nome do lugar: %s" % director.headline())

	# 2. Os telões de plantão mostram a manchete e mudam com a luta.
	var screens := main.find_children("Plantao*", "Node3D", false, false)
	_check(screens.size() >= 3, "há telões de plantão na cidade (%d)" % screens.size())
	var shown := true
	for screen: Node in screens:
		shown = shown and screen.call("headline_text") == director.headline()
	_check(shown, "todos os telões mostram a manchete do round")
	_check(await _wait_until(func() -> bool: return director.phase == 2, 5.0), "o round começa")
	await process_frame
	await process_frame
	_check((screens[0].get("_tag") as Label3D).text == "AO VIVO", "na luta o telão diz AO VIVO")

	# 3. Vencer o round anuncia outro caso, diferente do anterior.
	var start := Time.get_ticks_msec()
	while director.phase == 2 and Time.get_ticks_msec() - start < 20000:
		for enemy in director.living().duplicate():
			enemy.get_node("Health").damage(99999.0)
		await process_frame
	_check(director.round_number == 2 and announced.size() >= 1 and announced[-1][0] == 2, "o round 2 foi anunciado")
	_check(director.occurrence != null and director.occurrence != first, "o caso não repete em seguida")
	await process_frame
	_check(screens[0].call("headline_text") == director.headline(), "o telão troca para a manchete nova")

	# 3b. Duas ofertas (tarefa 044): outro caso noutro lugar, e o heroi escolhe indo ate la.
	var offered: Resource = director.alternative_district
	var offered_case: Resource = director.alternative_occurrence
	_check(offered != null and offered_case != null, "o round 2 oferece um segundo caso")
	_check(offered != director.district and offered != data.districts[0] and not offered.boss_arena,
			"a segunda oferta fica noutro lugar, fora da praca de onde ele vem e da arena da chefe")
	_check(offered_case != director.occurrence and offered_case.fits(2, false, offered.title), "o segundo caso e outro e serve ao lugar dele")
	_check(screens[0].call("second_text") == offered_case.title_for(offered.title), "o telao mostra as duas ofertas: %s" % screens[0].call("second_text"))
	var player: Node3D = get_first_node_in_group(&"player")
	player.global_position = offered.anchor + Vector3.UP * 0.2
	player.reset_physics_interpolation()
	_check(await _wait_until(func() -> bool: return director.phase == 2, 5.0), "chegar ao segundo lugar comeca o round")
	_check(director.district == offered and director.occurrence == offered_case, "o round e o caso escolhido")
	_check(director.alternative_district == null, "a oferta recusada some")
	await process_frame
	_check(screens[0].call("headline_text") == director.headline() and screens[0].call("second_text") == "",
			"o telao fica so com o caso escolhido")
	director.round_number = 4
	director.call("_prepare", 0.3)
	_check(director.alternative_district == null, "round de chefe tem uma oferta so")

	# 4. Regras do sorteio: chefe só em round de chefe, lugar e round mínimo respeitados.
	var legal := true
	var boss_ok := true
	for number: int in [1, 2, 3, 4, 5, 7, 10]:
		director.round_number = number
		for place: Resource in data.districts:
			director.district = place
			for attempt: int in 12:
				var picked: Resource = director.call("_pick_occurrence")
				var boss: bool = director.is_boss_round(number)
				if picked == null or not picked.fits(number, boss, place.title):
					legal = false
				if picked and picked.boss != boss:
					boss_ok = false
				director.occurrence = picked
	_check(legal, "todo caso sorteado serve ao round e ao lugar")
	_check(boss_ok, "caso de chefe só sai em round de chefe")

	# 5. O caso puxa o sorteio para o inimigo dele.
	var favored: Resource = null
	for option: Resource in data.occurrences:
		if option.favored and not option.boss:
			favored = option
			break
	director.occurrence = favored
	var plain := 0.0
	var boosted := 0.0
	for enemy: Resource in data.enemies:
		if enemy.scene == favored.favored:
			plain = enemy.weight
			boosted = director.call("_weight", enemy)
	_check(boosted > plain and is_equal_approx(boosted, plain * favored.favor), "peso do inimigo do caso multiplicado (%.1f -> %.1f)" % [plain, boosted])

	# 6. Sem ocorrências nos dados, o round volta a ser só o lugar.
	data.occurrences.clear()
	director.occurrence = null
	director.district = data.districts[0]
	_check(director.call("_pick_occurrence") == null and director.headline() == data.districts[0].title, "sem ocorrências a manchete é o nome do lugar")

	load("res://scripts/enemies/enemy_grunt.gd").calm = false
	quit(1 if _fails > 0 else 0)
