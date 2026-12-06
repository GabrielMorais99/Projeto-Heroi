class_name EncounterDirector
extends EnemySpawner

# Dá começo e fim à luta da praça (tarefa 016). No lugar de repor capangas para
# sempre, toca as levas de `encounter` em ordem; quando a última cai, mostra o
# quadro final com a nota de estilo. Enter começa outra transmissão.
# Sem `encounter`, comporta-se como o EnemySpawner comum.

signal wave_started(index: int, total: int)
signal finished(result: Dictionary)

@export var encounter: EncounterData
@export var restart_key: Key = KEY_ENTER

var wave: int = 0
var defeated: int = 0
var elapsed: float = 0.0
var damage_taken: float = 0.0
var peak_points: float = 0.0

var _panel: EncounterPanel
var _style: StyleRank
var _points_sum: float = 0.0
var _fighting: bool = false
var _done: bool = false
var _last_health: float = -1.0
## Momento (ms) em que o quadro final apareceu; o reinício espera um pouco depois dele.
var _finished_at: int = 0


func _ready() -> void:
	if not encounter or encounter.waves.is_empty():
		return
	var layer := CanvasLayer.new()
	layer.name = &"EncounterLayer"
	add_child(layer)
	_panel = EncounterPanel.new()
	layer.add_child(_panel)
	_watch_player.call_deferred()
	if _living > 0:
		get_tree().create_timer(1.0, false).timeout.connect(_announce)
	else:
		# Encontro sem inimigos postos à mão: a primeira leva nasce dos pontos.
		_spawn_wave.call_deferred()


func _watch_player() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as PlayerController
	if not player:
		return
	player.attack_hit.connect(_on_player_attack_hit)
	var health := player.get_node_or_null(^"Health") as Health
	if health:
		_last_health = health.current
		health.changed.connect(_on_player_health_changed)


# Só golpes em inimigos deste encontro contam (o boneco de treino não liga o relógio).
func _on_player_attack_hit(_attack: AttackData, target: Hurtbox) -> void:
	if target and is_ancestor_of(target):
		_fighting = true


func _on_player_health_changed(current: float, _maximum: float) -> void:
	if _last_health >= 0.0 and current < _last_health and not _done:
		damage_taken += _last_health - current
		_fighting = true
	_last_health = current


func _process(delta: float) -> void:
	# Entre uma leva e outra o relógio e a média da nota esperam.
	if not _panel or _done or not _fighting or _living <= 0:
		return
	elapsed += delta
	_sample_style(delta)


func _sample_style(delta: float) -> void:
	if not _style:
		var found := get_tree().root.find_children("*", "StyleRank", true, false)
		if not found.is_empty():
			_style = found[0] as StyleRank
	if _style:
		peak_points = maxf(peak_points, _style.points)
		_points_sum += _style.points * delta


func _status() -> String:
	return "%s  ·  leva %d/%d  ·  restam %d" % [encounter.title, wave + 1, encounter.waves.size(), _living]


func _announce() -> void:
	if _done or not _panel:
		return
	_panel.set_status(_status())
	var text := encounter.waves[wave].announce
	if text != "":
		# O grupo tem o HUD (texto) e a página de quadrinho (close no inimigo).
		get_tree().call_group(&"hud", &"show_alert", text)
	wave_started.emit(wave, encounter.waves.size())


func _on_enemy_died() -> void:
	if not _panel:
		await super()
		return
	_living -= 1
	defeated += 1
	_fighting = true
	if _living > 0:
		_panel.set_status(_status())
		return
	if wave + 1 >= encounter.waves.size():
		# O golpe final ainda vai render pontos de estilo neste mesmo quadro.
		_done = true
		_finish.call_deferred()
		return
	_panel.set_status("%s  ·  próxima leva..." % encounter.title)
	await get_tree().create_timer(encounter.next_wave_delay, false).timeout
	wave += 1
	_spawn_wave()


func _spawn_wave() -> void:
	var data := encounter.waves[wave]
	var scene := data.enemy_scene if data.enemy_scene else enemy_scene
	var spots: Array[Transform3D] = []
	if data.spawn_points.is_empty():
		spots = _formation.duplicate()
	else:
		for point: Vector3 in data.spawn_points:
			spots.append(Transform3D(Basis.IDENTITY, point))
	for spot: Transform3D in spots:
		var enemy := scene.instantiate() as EnemyGrunt
		enemy.transform = spot
		_track(enemy)
		add_child(enemy)
	_announce()


func _finish() -> void:
	_sample_style(0.0)
	_finished_at = Time.get_ticks_msec()
	var per_rank := _style.points_per_rank if _style else 100.0
	var mean := _points_sum / maxf(elapsed, 0.01)
	var top := StyleRank.RANKS.size() - 1
	var result := {
		&"time": elapsed,
		&"defeated": defeated,
		&"damage": damage_taken,
		&"peak": clampi(int(ceilf(peak_points / per_rank)), 0, top),
		# Nota final: meio caminho entre a média da luta e o melhor momento.
		&"grade": clampi(int(ceilf((mean + peak_points) * 0.5 / per_rank)), 1, top),
	}
	_panel.set_status("")
	_panel.show_results(encounter.title, result, OS.get_keycode_string(restart_key))
	finished.emit(result)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not _done or not key or not key.pressed or key.echo:
		return
	if key.physical_keycode != restart_key and not (restart_key == KEY_ENTER and key.physical_keycode == KEY_KP_ENTER):
		return
	# Um Enter no instante do último golpe não fecha o quadro antes de dar para ler.
	if _finished_at == 0 or Time.get_ticks_msec() - _finished_at < 1000:
		return
	get_viewport().set_input_as_handled()
	_done = false
	_finished_at = 0
	_fighting = false
	wave = 0
	defeated = 0
	elapsed = 0.0
	damage_taken = 0.0
	peak_points = 0.0
	_points_sum = 0.0
	_panel.hide_results()
	_spawn_wave()
