class_name SurvivalDirector
extends Node3D

# Modo de sobrevivência (tarefa 024): rounds sem fim pela cidade. Cada round acontece num
# lugar; os inimigos nascem em grupos perto do herói e o caçam. Entre rounds há um intervalo
# em que a nota de estilo vira vida. Se a vida do herói acaba, a transmissão sai do ar.

signal round_started(number: int, district: SurvivalDistrict)
## O plantão anunciou o caso do próximo round (`occurrence` pode ser nulo).
signal occurrence_announced(number: int, occurrence: SurvivalOccurrence, district: SurvivalDistrict)
signal round_cleared(number: int, grade: int)
signal game_over(result: Dictionary)

enum Phase { BREAK, TRAVEL, FIGHT, OVER }

const WORLD_MASK: int = 1

@export var data: SurvivalData
## Nós da cena de treino que este modo substitui (apagados ao começar).
@export var replaces: Array[NodePath] = []
## Pula o intervalo e recomeça depois do fim.
@export var skip_key: Key = KEY_ENTER
## Onde o recorde fica salvo; vazio = não salva.
@export var record_path: String = "user://sobrevivencia.cfg"

var phase: Phase = Phase.BREAK
var round_number: int = 0
var district: SurvivalDistrict
## O caso do round atual (tarefa 043); nulo quando os dados não têm ocorrências.
var occurrence: SurvivalOccurrence
## Segunda oferta do intervalo (tarefa 044): outro caso noutro lugar. O herói escolhe indo
## até um dos dois; nulo quando só há uma (round 1, chefe, poucos lugares).
var alternative_district: SurvivalDistrict
var alternative_occurrence: SurvivalOccurrence
var defeated: int = 0
var elapsed: float = 0.0
var best_grade: int = 0
var record_round: int = 0

var _panel: SurvivalPanel
var _player: PlayerController
var _style: StyleRank
var _timer: float = 0.0
var _queue: Array[PackedScene] = []
var _alive: Array[EnemyGrunt] = []
var _far: Dictionary[EnemyGrunt, float] = {}
var _squad_left: float = 0.0
var _round_time: float = 0.0
var _points_sum: float = 0.0
var _peak: float = 0.0
var _last_grade: int = 0


func _ready() -> void:
	for path: NodePath in replaces:
		var node := get_node_or_null(path)
		if node:
			node.queue_free()
	if not data or data.districts.is_empty() or data.enemies.is_empty():
		set_process(false)
		return
	_load_record()
	var layer := CanvasLayer.new()
	layer.name = &"SurvivalLayer"
	layer.layer = 4
	add_child(layer)
	_panel = SurvivalPanel.new()
	layer.add_child(_panel)
	_watch_player.call_deferred()
	_prepare(data.warning_time)


func _watch_player() -> void:
	_player = get_tree().get_first_node_in_group(&"player") as PlayerController
	if _player:
		_player.health.died.connect(_on_player_died)


## Inimigos vivos mais os que ainda vão nascer neste round.
func remaining() -> int:
	return _alive.size() + _queue.size()


func living() -> Array[EnemyGrunt]:
	return _alive


## Inimigos vivos deste round que estão no Exílio (desenhos noutra camada).
func exiled_living() -> Array[EnemyGrunt]:
	var found: Array[EnemyGrunt] = []
	for enemy: EnemyGrunt in _alive:
		if not is_instance_valid(enemy):
			continue
		var lock := enemy.get_node_or_null(^"PlaneLock") as PlaneLock
		if lock and lock.is_drawn():
			found.append(enemy)
	return found


func budget_for(number: int) -> int:
	return data.base_budget + data.budget_per_round * number


func max_alive_for(number: int) -> int:
	return mini(data.alive_cap, int(data.alive_base + data.alive_per_round * number))


func is_boss_round(number: int) -> bool:
	return data.boss_every > 0 and data.boss_scene != null and number % data.boss_every == 0


func _process(delta: float) -> void:
	if not _player:
		return
	match phase:
		Phase.BREAK:
			_timer -= delta
			if _timer <= 0.0:
				phase = Phase.TRAVEL
				_timer = data.travel_time
		Phase.TRAVEL:
			_timer -= delta
			if _hero_at(alternative_district) and not _hero_arrived():
				_take_alternative()
			if _timer <= 0.0 or _hero_arrived():
				_begin_fight()
		Phase.FIGHT:
			_tick_fight(delta)
	_refresh_panel()


func _hero_arrived() -> bool:
	return _hero_at(district)


func _hero_at(place: SurvivalDistrict) -> bool:
	if not place:
		return false
	var offset := _player.global_position - place.anchor
	offset.y = 0.0
	return offset.length() <= place.radius


# O herói foi para a segunda oferta: ela vira o round.
func _take_alternative() -> void:
	district = alternative_district
	occurrence = alternative_occurrence


## Lugar para onde o marcador aponta: no intervalo, a oferta mais perto do herói.
func guide() -> SurvivalDistrict:
	if not alternative_district or phase == Phase.FIGHT or phase == Phase.OVER or not _player:
		return district
	var hero := _player.global_position
	if hero.distance_squared_to(alternative_district.anchor) < hero.distance_squared_to(district.anchor):
		return alternative_district
	return district


# Próximo round: sorteia o lugar e dá `wait` segundos antes de ele começar.
func _prepare(wait: float) -> void:
	round_number += 1
	var previous := district
	district = _pick_district()
	occurrence = _pick_occurrence(district, [occurrence])
	alternative_district = _pick_alternative(previous)
	alternative_occurrence = _pick_occurrence(alternative_district, [occurrence]) if alternative_district else null
	if alternative_district and not alternative_occurrence:
		alternative_district = null
	phase = Phase.BREAK
	_timer = wait
	occurrence_announced.emit(round_number, occurrence, district)


# Segundo lugar oferecido: nem o do round anterior, nem o da primeira oferta, nem arena de chefe.
func _pick_alternative(previous: SurvivalDistrict) -> SurvivalDistrict:
	if round_number <= 1 or is_boss_round(round_number) or data.occurrences.is_empty():
		return null
	var options: Array[SurvivalDistrict] = []
	for option: SurvivalDistrict in data.districts:
		if option != district and option != previous and not option.boss_arena:
			options.append(option)
	return options.pick_random() if not options.is_empty() else null


## Manchete do round atual: a da ocorrência ou, sem ela, o nome do lugar.
func headline() -> String:
	return occurrence.title_for(district.title) if occurrence else district.title


# Sorteia por peso um caso que sirva ao round e ao lugar `place`, fora os de `skip`
# (o do round anterior, o da outra oferta). Sem `place`, vale o lugar do round.
func _pick_occurrence(place: SurvivalDistrict = null, skip: Array = []) -> SurvivalOccurrence:
	if not place:
		place = district
		skip = [occurrence]
	var boss := is_boss_round(round_number)
	var options: Array[SurvivalOccurrence] = []
	var weights := PackedFloat32Array()
	var fallback: SurvivalOccurrence = null
	for option: SurvivalOccurrence in data.occurrences:
		if not option or not option.fits(round_number, boss, place.title):
			continue
		if option in skip:
			fallback = option
			continue
		options.append(option)
		weights.append(maxf(option.weight, 0.0))
	if options.is_empty():
		# Só um caso já usado serve: na oferta principal repete em vez de ficar sem manchete.
		return fallback if place == district else null
	var index := RandomNumberGenerator.new().rand_weighted(weights)
	return options[maxi(index, 0)]


func _pick_district() -> SurvivalDistrict:
	if round_number == 1:
		return data.districts[0]
	var boss := is_boss_round(round_number)
	var options: Array[SurvivalDistrict] = []
	for option: SurvivalDistrict in data.districts:
		if boss and option.boss_arena:
			return option
		if option != district:
			options.append(option)
	return options.pick_random() if not options.is_empty() else data.districts[0]


func _begin_fight() -> void:
	phase = Phase.FIGHT
	alternative_district = null
	alternative_occurrence = null
	_round_time = 0.0
	_points_sum = 0.0
	_peak = 0.0
	_squad_left = 0.0
	_far.clear()
	_fill_queue()
	var boss := is_boss_round(round_number)
	if occurrence:
		_alert("ROUND %d · %s" % [round_number, headline()])
	else:
		_alert("ROUND %d · %s" % [round_number, "A MONTADORA ENTRA EM CENA" if boss else district.title])
	round_started.emit(round_number, district)


func _fill_queue() -> void:
	_queue.clear()
	var budget := budget_for(round_number)
	if is_boss_round(round_number):
		_queue.append(data.boss_scene)
		budget = int(budget * data.boss_escort)
	while budget > 0:
		var options: Array[SurvivalEnemy] = []
		var total := 0.0
		for option: SurvivalEnemy in data.enemies:
			if option.scene and option.first_round <= round_number and option.cost <= budget:
				options.append(option)
				total += _weight(option)
		if options.is_empty():
			break
		var roll := randf() * total
		var chosen := options[-1]
		for option: SurvivalEnemy in options:
			roll -= _weight(option)
			if roll <= 0.0:
				chosen = option
				break
		_queue.append(chosen.scene)
		budget -= maxi(chosen.cost, 1)


# Peso do inimigo no sorteio: a ocorrência multiplica o do tipo que ela traz.
func _weight(option: SurvivalEnemy) -> float:
	if occurrence and occurrence.favored and option.scene == occurrence.favored:
		return option.weight * occurrence.favor
	return option.weight


func _tick_fight(delta: float) -> void:
	_round_time += delta
	elapsed += delta
	if not _style:
		var found := get_tree().root.find_children("*", "StyleRank", true, false)
		if not found.is_empty():
			_style = found[0] as StyleRank
	if _style:
		_peak = maxf(_peak, _style.points)
		_points_sum += _style.points * delta
	_squad_left -= delta
	if not _queue.is_empty() and _squad_left <= 0.0:
		_squad_left = data.squad_interval
		var room := max_alive_for(round_number) - _alive.size()
		for index: int in mini(mini(room, data.squad_size), _queue.size()):
			_spawn(_queue.pop_front())
	_pull_stragglers(delta)


func _spawn(scene: PackedScene) -> void:
	var enemy := scene.instantiate() as EnemyGrunt
	if not enemy:
		return
	enemy.hunting = true
	enemy.position = _find_spot()
	_alive.append(enemy)
	enemy.died.connect(_on_enemy_died.bind(enemy), CONNECT_ONE_SHOT)
	add_child(enemy)
	enemy.reset_physics_interpolation()


# Chão livre a alguns metros do herói e à vista dele (nada de nascer atrás de parede).
func _find_spot() -> Vector3:
	var hero := _player.global_position
	var eye := hero + Vector3.UP * 1.1
	var space := get_world_3d().direct_space_state
	for attempt: int in 24:
		var angle := randf() * TAU
		var away := Vector3(cos(angle), 0.0, sin(angle)) * randf_range(data.spawn_min, data.spawn_max)
		var sight := PhysicsRayQueryParameters3D.create(eye, eye + away, WORLD_MASK, [_player.get_rid()])
		if not space.intersect_ray(sight).is_empty():
			continue
		var drop := PhysicsRayQueryParameters3D.create(eye + away, eye + away + Vector3.DOWN * 30.0, WORLD_MASK)
		var ground := space.intersect_ray(drop)
		if ground.is_empty() or (ground.normal as Vector3).y < 0.7:
			continue
		return (ground.position as Vector3) + Vector3.UP * 0.05
	# Cercado de paredes: nasce colado no herói.
	var near := randf() * TAU
	return hero + Vector3(cos(near), 0.0, sin(near)) * 3.0


# Quem ficou preso longe (ou caiu do mapa) volta para perto do herói. Exilado não conta.
func _pull_stragglers(delta: float) -> void:
	var hero := _player.global_position
	for enemy: EnemyGrunt in _alive:
		var lock := enemy.get_node_or_null(^"PlaneLock") as PlaneLock
		var offset := enemy.global_position - hero
		var fell := offset.y < -20.0
		offset.y = 0.0
		if not fell and (offset.length() <= data.leash or (lock and lock.is_drawn())):
			_far.erase(enemy)
			continue
		_far[enemy] = _far.get(enemy, 0.0) + delta
		if fell or _far[enemy] >= data.leash_time:
			_far.erase(enemy)
			enemy.global_position = _find_spot()
			enemy.velocity = Vector3.ZERO
			enemy.reset_physics_interpolation()


func _on_enemy_died(enemy: EnemyGrunt) -> void:
	_alive.erase(enemy)
	_far.erase(enemy)
	if phase != Phase.FIGHT:
		return
	defeated += 1
	if remaining() == 0:
		_clear_round()


func _clear_round() -> void:
	_last_grade = _grade()
	best_grade = maxi(best_grade, _last_grade)
	var health := _player.health
	var before := health.current
	health.heal(health.max_health * data.heal_per_grade * _last_grade)
	var healed := int(roundf(health.current - before))
	var text := "ROUND %d VENCIDO · NOTA %s" % [round_number, StyleRank.RANKS[_last_grade]]
	if healed > 0:
		text += " · +%d DE VIDA" % healed
	_alert(text)
	round_cleared.emit(round_number, _last_grade)
	_prepare(data.break_time)


# Nota do round: meio caminho entre a média da luta e o melhor momento (como na tarefa 016).
func _grade() -> int:
	var top := StyleRank.RANKS.size() - 1
	if not _style:
		return 1
	var mean := _points_sum / maxf(_round_time, 0.01)
	return clampi(int(ceilf((mean + _peak) * 0.5 / _style.points_per_rank)), 1, top)


func _on_player_died() -> void:
	if phase == Phase.OVER:
		return
	var reached := round_number - 1
	phase = Phase.OVER
	for enemy: EnemyGrunt in _alive:
		if is_instance_valid(enemy):
			enemy.queue_free()
	_alive.clear()
	_queue.clear()
	_far.clear()
	var is_record := reached > record_round
	if is_record:
		record_round = reached
		_save_record()
	var result := {
		&"round": reached,
		&"defeated": defeated,
		&"time": elapsed,
		&"grade": best_grade,
		&"record": record_round,
		&"new_record": is_record,
	}
	_panel.show_results(data.title, result, OS.get_keycode_string(skip_key))
	game_over.emit(result)


## Recomeça do round 1.
func restart() -> void:
	round_number = 0
	defeated = 0
	elapsed = 0.0
	best_grade = 0
	_last_grade = 0
	_panel.hide_results()
	_prepare(data.warning_time)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not _panel or not key or not key.pressed or key.echo or key.physical_keycode != skip_key:
		return
	if phase == Phase.OVER:
		get_viewport().set_input_as_handled()
		restart()
	elif phase == Phase.BREAK:
		get_viewport().set_input_as_handled()
		_timer = 0.0


func _only_exiled_remaining() -> bool:
	if phase != Phase.FIGHT or not _queue.is_empty() or _alive.is_empty():
		return false
	return exiled_living().size() == _alive.size()


func _nearest_exiled() -> EnemyGrunt:
	var best: EnemyGrunt = null
	var best_distance := INF
	for enemy: EnemyGrunt in exiled_living():
		var distance := enemy.global_position.distance_to(_player.global_position)
		if distance < best_distance:
			best = enemy
			best_distance = distance
	return best


func _refresh_panel() -> void:
	var where := district.title
	# Com ocorrência, o letreiro diz o caso e o marcador continua dizendo o lugar.
	var what := "%s  ·  %s" % [headline(), where] if occurrence else where
	if alternative_district:
		what = "%s  ·  ou  %s  ·  %s" % [what, alternative_occurrence.title_for(alternative_district.title), alternative_district.title]
	var hint := ""
	var marker := false
	var marker_at := guide().anchor + Vector3.UP * 2.0
	var marker_label := guide().title
	var marker_color := SurvivalPanel.GUIDE
	match phase:
		Phase.BREAK:
			marker = not _hero_at(guide())
			hint = "%s · pular o intervalo" % OS.get_keycode_string(skip_key)
			_panel.set_status("%s  ·  round %d em %d s  ·  %s" % [data.title, round_number, ceili(_timer), what])
		Phase.TRAVEL:
			marker = true
			hint = "a Produção te alcança em %d s" % ceili(_timer)
			if alternative_district:
				_panel.set_status("%s  ·  round %d  ·  escolha: %s ou %s" % [data.title, round_number, where, alternative_district.title])
			elif occurrence:
				_panel.set_status("%s  ·  round %d  ·  %s  ·  vá até %s" % [data.title, round_number, headline(), where])
			else:
				_panel.set_status("%s  ·  round %d  ·  vá até %s" % [data.title, round_number, where])
		Phase.FIGHT:
			if _only_exiled_remaining():
				var target := _nearest_exiled()
				marker = target != null
				if target:
					marker_at = target.global_position + Vector3.UP * 1.6
					marker_label = "EXILADO"
					marker_color = SurvivalPanel.EXILE
				hint = "Exílio traz de volta  ·  Modo Desenho luta no papel"
				_panel.set_status("%s  ·  round %d  ·  %s  ·  %d no Exílio" % [data.title, round_number, where, remaining()])
			else:
				_panel.set_status("%s  ·  round %d  ·  %s  ·  restam %d" % [data.title, round_number, where, remaining()])
		Phase.OVER:
			_panel.set_status("")
	_panel.set_hint(hint)
	_panel.set_marker(marker, marker_at, marker_label, marker_color)


func _alert(text: String) -> void:
	var hud := get_tree().get_first_node_in_group(&"hud")
	if hud and hud.has_method(&"show_alert"):
		hud.call(&"show_alert", text)


func _load_record() -> void:
	var file := ConfigFile.new()
	if record_path != "" and file.load(record_path) == OK:
		record_round = file.get_value("recorde", "round", 0)


func _save_record() -> void:
	if record_path == "":
		return
	var file := ConfigFile.new()
	file.set_value("recorde", "round", record_round)
	file.save(record_path)
