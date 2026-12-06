class_name PlazaAmbience
extends Node3D

# Som ambiente da praça (tarefa 052), por baixo dos sons do herói (que tocam a −10 dB):
# - trânsito distante: dois laços de rumor nas bocas da avenida e, de tempos em tempos,
#   um carro passando ou uma buzina num ponto sorteado das avenidas;
# - multidão: um murmúrio por trecho do público, que cresce com o herói perto e com a
#   nota de estilo; aplauso e cliques de celular nos golpes fortes; grito da torcida no
#   `roared` do CrowdStand;
# - locutor do telão ao vivo: frases em sílabas inventadas de tempos em tempos, e uma
#   empolgada depois do grito. Enquanto ele fala, o murmúrio baixa.
#
# Os arquivos vêm de tools/make_ambience.py (síntese própria). Os players são criados
# aqui, por código, num número fixo (cada tipo de som tem os seus; one-shots giram num
# rodízio pequeno): nenhum nó é criado por som tocado.
#
# O nó fica no centro da praça (a origem da cidade): as posições exportadas são locais.
# Relógio: tempo real sem as pausas, como o público. O áudio do Godot não segue o
# Engine.time_scale, então o hitstop não atrasa aplauso, clique nem frase. Os players
# herdam o process_mode e param junto com a árvore na pausa.

enum Cue { APPLAUSE, SHUTTER, HYPE }

const FOLDER := "res://assets/audio/ambience/"
const LINE_COUNT: int = 6
const HYPE_COUNT: int = 2
const CHEER_SOUNDS: int = 2
const SHUTTER_SOUNDS: int = 3
const STREET_SOUNDS: int = 2
const STREET_VOICES: int = 2
const APPLAUSE_VOICES: int = 2
const SHUTTER_VOICES: int = 4
## Golpe em grupo: o attack_hit sai uma vez por alvo, mas a reação é uma só (como o público).
const BURST_WINDOW_USEC: int = 150_000
const APPLAUSE_DELAY_USEC: int = 150_000
const APPLAUSE_GAP_USEC: int = 1_500_000
const SHUTTER_SPREAD_USEC: int = 400_000
const MIN_SHUTTERS: int = 3
const MAX_SHUTTERS: int = 6
## Os três trechos gritam no mesmo quadro: um grito por trecho e uma frase só por subida.
const ROAR_DEDUP_USEC: int = 500_000
## Depois de um grito, a nota oscilando em volta de S não repete (como o papel picado).
const CHEER_COOLDOWN_USEC: int = 12_000_000
const SEARCH_USEC: int = 500_000
const RANK_SEARCH_USEC: int = 2_000_000
## Altura das fontes: o murmúrio e o grito saem da altura das cabeças, os cliques da mão.
const CROWD_HEIGHT: float = 1.2
const PHONE_HEIGHT: float = 1.7
## Quanto o volume pode passar do `volume_db` com a câmera colada na fonte (max_db).
const NEAR_HEADROOM_DB: float = 2.0
## Fração do laço entre o começo de um murmúrio e o do seguinte (razão áurea: os pontos
## de partida ficam espalhados para qualquer número de trechos).
const LOOP_SPREAD: float = 0.618
## Espera na saída para a thread de áudio tirar os sons parados (ver _exit_tree).
const EXIT_DRAIN_MSEC: int = 50

@export_group("Trânsito")
## Cada um dos dois laços; somados, dão uns −22 dB no centro da praça.
@export_range(-60.0, 0.0) var traffic_db: float = -25.0
@export var traffic_spots: Array[Vector3] = [Vector3(-45.0, 1.0, 19.0), Vector3(45.0, 1.0, 19.0)]
@export var traffic_unit_size: float = 50.0
@export_range(-60.0, 0.0) var car_db: float = -20.0
@export_range(-60.0, 0.0) var horn_db: float = -23.0
@export_range(0.0, 1.0) var horn_chance: float = 0.35
## Faixas das avenidas onde passam carros e tocam buzinas (locais, achatadas em y): a
## leste-oeste que corta o sul da praça e as avenidas norte e sul.
@export var avenues: Array[AABB] = [
	AABB(Vector3(-66.0, 1.0, 14.5), Vector3(132.0, 0.0, 10.0)),
	AABB(Vector3(-3.0, 1.0, -64.0), Vector3(6.0, 0.0, 31.0)),
	AABB(Vector3(-3.0, 1.0, 33.0), Vector3(6.0, 0.0, 31.0)),
]
@export var street_min_distance: float = 25.0
## Segundos entre um carro (ou buzina) e o próximo.
@export var street_every: Vector2 = Vector2(4.0, 10.0)

@export_group("Multidão")
## Murmúrio de um trecho, ouvido de perto.
@export_range(-60.0, 0.0) var crowd_db: float = -18.0
## +8 dB (o do briefing) deixava o murmúrio no nível dos golpes com a luta na faixa.
@export var near_boost_db: float = 5.0
## Teto do murmúrio (antes de baixar para o locutor): a cama nunca cobre os golpes.
@export_range(-60.0, 0.0) var crowd_max_db: float = -13.0
## O herói a menos disto de um trecho aumenta o murmúrio; a menos de `full_boost_distance`,
## o aumento é todo.
@export var near_distance: float = 15.0
@export var full_boost_distance: float = 4.0
## Aumento do murmúrio por nota de estilo (índice em StyleRank.RANKS; A = 4, S = 5).
@export var style_boost_db: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 2.0, 3.0, 4.0, 4.0])
## Quanto o murmúrio baixa com o locutor falando.
@export var duck_db: float = 3.0
## Tempo para o volume do murmúrio chegar (95 %) ao alvo, em dB.
@export var follow_time: float = 1.5
@export_range(-60.0, 0.0) var cheer_db: float = -9.0
@export_range(-60.0, 0.0) var applause_db: float = -10.0
@export_range(-60.0, 0.0) var shutter_db: float = -14.0
## O mesmo corte de golpe forte dos drones e do público.
@export var heavy_shake: float = 0.10
@export var photo_range: float = 30.0

@export_group("Locutor")
@export_range(-60.0, 0.0) var announcer_db: float = -13.0
## Atenuação fraca: ouvido da praça inteira.
@export var announcer_unit_size: float = 30.0
## Segundos entre o fim de uma frase e a próxima frase normal.
@export var line_every: Vector2 = Vector2(18.0, 35.0)
## Segundos entre o grito e a frase empolgada: depois do pico do grito, quando ele
## sustenta e cai (a 0,4 s a frase sumia embaixo dele, na mesma faixa de frequência).
@export var hype_delay: float = 1.4
## Quanto a frase empolgada sai acima da normal.
@export var hype_boost_db: float = 3.0

## Só para o teste: quantos gritos (um por trecho), aplausos e cliques já tocaram.
var cheers: int = 0
var applause: int = 0
var shutters: int = 0
## Só para o teste: quantas frases normais e empolgadas o locutor já começou.
var lines: int = 0
var hype_lines: int = 0

var _streams: Dictionary[String, AudioStreamWAV] = {}
var _traffic: Array[AudioStreamPlayer3D] = []
var _street: Array[AudioStreamPlayer3D] = []
var _applause: Array[AudioStreamPlayer3D] = []
var _shutters: Array[AudioStreamPlayer3D] = []
var _announcer: AudioStreamPlayer3D
# Um murmúrio e um grito por trecho do público, nos mesmos índices de _stands.
var _stands: Array[CrowdStand] = []
var _murmurs: Array[AudioStreamPlayer3D] = []
var _cheer_players: Array[AudioStreamPlayer3D] = []
var _murmur_db := PackedFloat32Array()
var _cheered_at := PackedInt64Array()
var _screen: LiveScreen
var _player: PlayerController
var _style: StyleRank
## Sons marcados para depois: [instante em µs, Cue, posição global].
var _pending: Array[Array] = []
var _next_street: int = 0
var _next_line: int = 0
var _speak_until: int = 0
var _last_line: String = ""
var _last_normal: int = -1
var _last_hype: int = -1
var _last_burst: int = -BURST_WINDOW_USEC
var _last_applause: int = -APPLAUSE_GAP_USEC
var _roar_at: int = -ROAR_DEDUP_USEC
var _roar_live: bool = false
var _last_cheer: int = -CHEER_COOLDOWN_USEC
var _next_search: int = 0
var _next_rank_search: int = 0
var _last_now: int = 0
var _paused_usec: int = 0
var _paused_at: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var traffic := _looped(_stream("traffic_loop"))
	for i: int in traffic_spots.size():
		var loop := _make_player("Traffic", traffic_db, traffic_unit_size, traffic_db + NEAR_HEADROOM_DB)
		loop.global_position = to_global(traffic_spots[i])
		# Cama, não ponto: pouca diferença entre os ouvidos.
		loop.panning_strength = 0.5
		_traffic.append(loop)
		if traffic != null:
			loop.stream = traffic
			loop.play(fmod(traffic.get_length() * LOOP_SPREAD * i, traffic.get_length()))
	for i: int in STREET_VOICES:
		_street.append(_make_player("Street", car_db, 20.0, car_db + 3.0))
	# Aplauso e cliques são agudos: sem o passa-baixa de distância do Godot.
	for i: int in APPLAUSE_VOICES:
		_applause.append(_make_player("Applause", applause_db, 15.0, applause_db + NEAR_HEADROOM_DB, false))
	for i: int in SHUTTER_VOICES:
		_shutters.append(_make_player("Shutter", shutter_db, 8.0, shutter_db + NEAR_HEADROOM_DB, false))
	_announcer = _make_player("Announcer", announcer_db, announcer_unit_size, announcer_db + NEAR_HEADROOM_DB)
	# Sem telão ao vivo na cena: fala de cima do centro da praça.
	_announcer.position = Vector3(0.0, 10.0, 0.0)

	var now := _now_usec()
	_last_now = now
	_next_street = now + _usec(_rng.randf_range(street_every.x, street_every.y))
	_next_line = now + _usec(_rng.randf_range(line_every.x, line_every.y))
	get_tree().node_added.connect(_on_node_added)
	# Depois do _ready de todos: o público, o telão (na cidade) e o HUD.
	_scan_scene.call_deferred()


func _process(_delta: float) -> void:
	var now := _now_usec()
	var step := clampf((now - _last_now) / 1_000_000.0, 0.0, 0.1)
	_last_now = now
	if now >= _next_search and (not is_instance_valid(_player) or not is_instance_valid(_style)):
		_next_search = now + SEARCH_USEC
		_find_player()
		_find_style(now)
	if not _pending.is_empty():
		_run_pending(now)
	if now >= _next_street:
		_next_street = now + _usec(_rng.randf_range(street_every.x, street_every.y))
		traffic_event()
	if now >= _next_line:
		speak(false)
	# O volume segue o alvo em dB: 95 % do caminho em `follow_time`.
	var blend := 1.0 - exp(-3.0 * step / maxf(follow_time, 0.01))
	for index: int in _stands.size():
		_murmur_db[index] = lerpf(_murmur_db[index], crowd_target_db(index), blend)
		_murmurs[index].volume_db = _murmur_db[index]
		_murmurs[index].max_db = _murmur_db[index] + NEAR_HEADROOM_DB


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED:
			_paused_at = Time.get_ticks_usec()
		NOTIFICATION_UNPAUSED:
			_paused_usec += Time.get_ticks_usec() - _paused_at


# Para tudo ao sair: um som ainda tocando segura o arquivo aberto no encerramento.
# Parar só marca o som para sair; quem o tira do servidor de áudio é a thread de áudio, no
# ciclo de mixagem seguinte. No fim do jogo (quit) o driver pode fechar antes desse ciclo,
# e o laço parado vaza junto com o arquivo ("resources still in use at exit"). Por isso a
# saída espera dois ciclos (o driver dummy do headless mistura a cada ~23 ms).
func _exit_tree() -> void:
	var stopped := false
	for node: Node in get_children():
		var player := node as AudioStreamPlayer3D
		if player != null and player.stream != null:
			player.stop()
			player.stream = null
			stopped = true
	_streams.clear()
	if stopped:
		OS.delay_msec(EXIT_DRAIN_MSEC)


# --- API (teste e depuração) -----------------------------------------------------------

## Quantos trechos do público têm murmúrio.
func stand_count() -> int:
	return _stands.size()


## O trecho do público `index` (os índices de `crowd_target_db` e `crowd_player`).
func crowd_stand(index: int) -> CrowdStand:
	return _stands[index]


## O player do murmúrio do trecho `index`.
func crowd_player(index: int) -> AudioStreamPlayer3D:
	return _murmurs[index]


## Volume-alvo (dB) do murmúrio do trecho `index`: `crowd_db`, mais até `near_boost_db`
## com o herói perto do trecho, mais `style_boost_db` pela nota de estilo, menos `duck_db`
## enquanto o locutor fala. O volume real segue este alvo em `follow_time`.
func crowd_target_db(index: int) -> float:
	var target := crowd_db
	if is_instance_valid(_player):
		var distance := _stand_distance(_stands[index], _player.global_position)
		var near := clampf((near_distance - distance) / maxf(near_distance - full_boost_distance, 0.01), 0.0, 1.0)
		target += near_boost_db * near * near * (3.0 - 2.0 * near)
	if is_instance_valid(_style) and not style_boost_db.is_empty():
		target += style_boost_db[clampi(_style.rank(), 0, style_boost_db.size() - 1)]
	target = minf(target, crowd_max_db)
	if is_speaking():
		target -= duck_db
	return target


## O locutor está falando agora?
func is_speaking() -> bool:
	return _now_usec() < _speak_until


## Força uma frase do locutor (empolgada com `hype`), cortando a que estiver tocando.
## Nunca repete a última frase do mesmo tipo.
func speak(hype: bool) -> void:
	var count := HYPE_COUNT if hype else LINE_COUNT
	var last := _last_hype if hype else _last_normal
	var pick := _rng.randi_range(0, count - 1)
	if last >= 0 and count > 1:
		pick = _rng.randi_range(0, count - 2)
		if pick >= last:
			pick += 1
	var sound := ("announcer_hype_%d" if hype else "announcer_%d") % (pick + 1)
	var stream := _stream(sound)
	var now := _now_usec()
	_next_line = now + _usec(_rng.randf_range(line_every.x, line_every.y))
	if stream == null:
		return
	if hype:
		_last_hype = pick
		hype_lines += 1
	else:
		_last_normal = pick
		lines += 1
	_last_line = sound + ".wav"
	_announcer.stream = stream
	_announcer.volume_db = announcer_db + (hype_boost_db if hype else 0.0)
	_announcer.max_db = _announcer.volume_db + NEAR_HEADROOM_DB
	_announcer.play()
	_speak_until = now + _usec(stream.get_length())
	_next_line = _speak_until + _usec(_rng.randf_range(line_every.x, line_every.y))


## Nome do arquivo da última frase do locutor ("" antes da primeira).
func last_line() -> String:
	return _last_line


## Toca um carro passando ou uma buzina num ponto sorteado das avenidas, a mais de
## `street_min_distance` m do centro da praça. Devolve o ponto (global).
func traffic_event() -> Vector3:
	var spot := to_global(_street_spot())
	var horn := _rng.randf() < horn_chance
	var sound := ("horn_%d" if horn else "car_pass_%d") % _rng.randi_range(1, STREET_SOUNDS)
	var volume := horn_db if horn else car_db
	var player := _play(_street, sound, spot, 0.06)
	if player != null:
		player.volume_db = volume
		player.max_db = volume + 3.0
	return spot


# --- montagem ----------------------------------------------------------------------------

func _make_player(node_name: String, volume: float, unit: float, cap: float, distance_filter: bool = true) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = node_name
	player.volume_db = volume
	player.unit_size = unit
	player.max_db = cap
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	if not distance_filter:
		player.attenuation_filter_db = 0.0
	add_child(player, true)
	return player


func _stream(sound: String) -> AudioStreamWAV:
	if not _streams.has(sound):
		var path := FOLDER + sound + ".wav"
		_streams[sound] = load(path) as AudioStreamWAV if ResourceLoader.exists(path) else null
	return _streams[sound]


## Liga o laço no próprio recurso (sem editar o .import): do começo ao fim do arquivo.
func _looped(stream: AudioStreamWAV) -> AudioStreamWAV:
	if stream != null:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	return stream


func _on_node_added(node: Node) -> void:
	if node is CrowdStand:
		_add_stand.call_deferred(node as CrowdStand)
	elif node is LiveScreen:
		_set_screen.call_deferred(node as LiveScreen)
	elif node is StyleRank and not is_instance_valid(_style):
		_style = node as StyleRank


## Público, telão e nota de estilo que já estavam na cena antes deste nó.
func _scan_scene() -> void:
	var root := get_tree().root
	for node: Node in root.find_children("*", "CrowdStand", true, false):
		_add_stand(node as CrowdStand)
	if not is_instance_valid(_screen):
		var screens := root.find_children("*", "LiveScreen", true, false)
		if not screens.is_empty():
			_set_screen(screens[0] as LiveScreen)
	_find_player()
	_next_rank_search = 0
	_find_style(_now_usec())


func _add_stand(stand: CrowdStand) -> void:
	if not is_instance_valid(stand) or not stand.is_inside_tree() or _stands.has(stand) or not is_inside_tree():
		return
	var index := _stands.size()
	var center := stand.to_global(Vector3(0.0, CROWD_HEIGHT, -(stand.rows - 1) * stand.row_gap * 0.5))
	var murmur := _make_player("Murmur" + stand.name, crowd_db, 12.0, crowd_db + NEAR_HEADROOM_DB)
	murmur.global_position = center
	murmur.panning_strength = 0.7
	var cheer := _make_player("Cheer" + stand.name, cheer_db, 15.0, cheer_db + 1.0)
	cheer.global_position = center
	_stands.append(stand)
	_murmurs.append(murmur)
	_cheer_players.append(cheer)
	_murmur_db.append(crowd_db)
	_cheered_at.append(-ROAR_DEDUP_USEC)
	var loop := _looped(_stream("crowd_loop"))
	if loop != null:
		murmur.stream = loop
		# Cada trecho começa num ponto do laço: os murmúrios não somam em fase.
		murmur.play(fmod(loop.get_length() * (LOOP_SPREAD * index + _rng.randf_range(0.0, 0.05)), loop.get_length()))
	stand.roared.connect(_on_roared.bind(stand))
	stand.tree_exiting.connect(_on_stand_exiting.bind(stand))


func _on_stand_exiting(stand: CrowdStand) -> void:
	var index := _stands.find(stand)
	if index < 0:
		return
	_murmurs[index].queue_free()
	_cheer_players[index].queue_free()
	_stands.remove_at(index)
	_murmurs.remove_at(index)
	_cheer_players.remove_at(index)
	_murmur_db.remove_at(index)
	_cheered_at.remove_at(index)


func _set_screen(screen: LiveScreen) -> void:
	if not is_instance_valid(screen) or not screen.is_inside_tree():
		return
	_screen = screen
	# Meio metro à frente da tela (+Z local do telão).
	_announcer.global_position = screen.global_position + screen.global_basis.z.normalized() * 0.5


func _find_player() -> void:
	var found := get_tree().get_first_node_in_group(&"player") as PlayerController
	if found == null or found == _player:
		return
	_player = found
	if not _player.attack_hit.is_connected(_on_attack_hit):
		_player.attack_hit.connect(_on_attack_hit)


func _find_style(now: int) -> void:
	if is_instance_valid(_style) or now < _next_rank_search:
		return
	_next_rank_search = now + RANK_SEARCH_USEC
	var found: Array[Node] = []
	if is_instance_valid(_player):
		found = _player.find_children("*", "StyleRank", true, false)
	if found.is_empty():
		found = get_tree().root.find_children("*", "StyleRank", true, false)
	if not found.is_empty():
		_style = found[0] as StyleRank


# --- reações -----------------------------------------------------------------------------

## Golpe forte: aplauso no trecho mais perto, 0,15 s depois (no máximo um a cada 1,5 s), e
## de 3 a 6 cliques de celular espalhados em 0,4 s pelos trechos a até `photo_range` m.
func _on_attack_hit(attack: AttackData, target: Node3D) -> void:
	if attack == null or attack.screen_shake < heavy_shake or _stands.is_empty():
		return
	var now := _now_usec()
	if now - _last_burst < BURST_WINDOW_USEC:
		return
	_last_burst = now
	var point := global_position
	if is_instance_valid(target):
		point = target.global_position
	elif is_instance_valid(_player):
		point = _player.global_position
	if now - _last_applause >= APPLAUSE_GAP_USEC:
		_last_applause = now
		var nearest := _stands[0]
		for stand: CrowdStand in _stands:
			if _stand_distance(stand, point) < _stand_distance(nearest, point):
				nearest = stand
		_pending.append([now + APPLAUSE_DELAY_USEC, Cue.APPLAUSE, _stand_point(nearest, point, CROWD_HEIGHT)])
	var near: Array[CrowdStand] = []
	for stand: CrowdStand in _stands:
		if _stand_distance(stand, point) <= photo_range:
			near.append(stand)
	if near.is_empty():
		return
	for k: int in _rng.randi_range(MIN_SHUTTERS, MAX_SHUTTERS):
		var stand := near[_rng.randi_range(0, near.size() - 1)]
		_pending.append([now + _rng.randi_range(0, SHUTTER_SPREAD_USEC), Cue.SHUTTER, _phone_spot(stand, point)])


## Grito da torcida: um por trecho (dedupe de 0,5 s por trecho) e, uma vez por subida, a
## frase empolgada do locutor. Grito pouco depois do último (nota em volta de S): nada.
func _on_roared(stand: CrowdStand) -> void:
	var index := _stands.find(stand)
	if index < 0:
		return
	var now := _now_usec()
	if now - _roar_at >= ROAR_DEDUP_USEC:
		_roar_at = now
		_roar_live = now - _last_cheer >= CHEER_COOLDOWN_USEC
		if _roar_live:
			_last_cheer = now
			_pending.append([now + _usec(hype_delay), Cue.HYPE, Vector3.ZERO])
	if not _roar_live or now - _cheered_at[index] < ROAR_DEDUP_USEC:
		return
	var stream := _stream("crowd_cheer_%d" % _rng.randi_range(1, CHEER_SOUNDS))
	if stream == null:
		return
	_cheered_at[index] = now
	var cheer := _cheer_players[index]
	cheer.stream = stream
	cheer.pitch_scale = _rng.randf_range(0.97, 1.03)
	cheer.play()
	cheers += 1


func _run_pending(now: int) -> void:
	var index := 0
	while index < _pending.size():
		var cue: Array = _pending[index]
		if now < int(cue[0]):
			index += 1
			continue
		_pending.remove_at(index)
		match int(cue[1]):
			Cue.APPLAUSE:
				if _play(_applause, "crowd_applause", cue[2], 0.05) != null:
					applause += 1
			Cue.SHUTTER:
				if _play(_shutters, "shutter_%d" % _rng.randi_range(1, SHUTTER_SOUNDS), cue[2], 0.08) != null:
					shutters += 1
			Cue.HYPE:
				speak(true)


## Toca `sound` num player do rodízio em `spot` (global): prefere um parado e, com todos
## ocupados, corta o que está tocando há mais tempo.
func _play(pool: Array[AudioStreamPlayer3D], sound: String, spot: Vector3, pitch_spread: float) -> AudioStreamPlayer3D:
	var stream := _stream(sound)
	if stream == null or pool.is_empty():
		return null
	var voice := pool[0]
	for player: AudioStreamPlayer3D in pool:
		if not player.playing:
			voice = player
			break
		if player.get_playback_position() > voice.get_playback_position():
			voice = player
	voice.stream = stream
	voice.global_position = spot
	voice.pitch_scale = _rng.randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	voice.play()
	return voice


# --- geometria -----------------------------------------------------------------------------

## Distância (no plano) de `point` à área do trecho: das filas do público até a faixa.
func _stand_distance(stand: CrowdStand, point: Vector3) -> float:
	var local := stand.to_local(point)
	var x := clampf(local.x, -stand.length * 0.5, stand.length * 0.5)
	var z := clampf(local.z, -(stand.rows - 1) * stand.row_gap, stand.tape_offset)
	return Vector2(local.x - x, local.z - z).length()


## Ponto do público mais perto de `point`, na altura `height`.
func _stand_point(stand: CrowdStand, point: Vector3, height: float) -> Vector3:
	var local := stand.to_local(point)
	return stand.to_global(Vector3(clampf(local.x, -stand.length * 0.5, stand.length * 0.5), height,
			clampf(local.z, -(stand.rows - 1) * stand.row_gap, 0.0)))


## Um figurante sorteado do trecho a até `photo_range` m de `point`, na altura da mão.
func _phone_spot(stand: CrowdStand, point: Vector3) -> Vector3:
	var count := stand.figure_count()
	for attempt: int in 6:
		if count == 0:
			break
		var spot := stand.home_position(_rng.randi_range(0, count - 1))
		if Vector2(spot.x - point.x, spot.z - point.z).length() <= photo_range:
			return spot + Vector3.UP * PHONE_HEIGHT
	return _stand_point(stand, point, PHONE_HEIGHT)


## Ponto sorteado (local) numa das avenidas, longe do centro; sem avenida boa, uma das
## bocas do trânsito.
func _street_spot() -> Vector3:
	var total := 0.0
	for lane: AABB in avenues:
		total += lane.size.x * lane.size.z
	for attempt: int in 12:
		if total <= 0.0:
			break
		var pick := _rng.randf() * total
		var lane: AABB = avenues.back()
		for candidate: AABB in avenues:
			var area := candidate.size.x * candidate.size.z
			if pick < area:
				lane = candidate
				break
			pick -= area
		var spot := lane.position + Vector3(_rng.randf() * lane.size.x, _rng.randf() * lane.size.y, _rng.randf() * lane.size.z)
		if Vector2(spot.x, spot.z).length() > street_min_distance:
			return spot
	if traffic_spots.is_empty():
		return Vector3(street_min_distance + 20.0, 1.0, 0.0)
	return traffic_spots[_rng.randi_range(0, traffic_spots.size() - 1)]


# --- relógio -------------------------------------------------------------------------------

## Relógio real sem as pausas: a frase marcada e o aplauso seguem de onde pararam.
func _now_usec() -> int:
	return Time.get_ticks_usec() - _paused_usec


func _usec(seconds: float) -> int:
	return int(seconds * 1_000_000.0)
