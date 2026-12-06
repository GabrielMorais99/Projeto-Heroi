extends SceneTree

# Tarefa 052: som ambiente da praça. Os arquivos de tools/make_ambience.py (44,1 kHz,
# mono, pico ≤ −1 dBFS, laços sem estalo, pasta ≤ 6 MB); a montagem na Arena (murmúrio
# por trecho do público, trânsito, locutor no telão); as reações (grito, aplauso,
# cliques, golpe leve, com o tempo do jogo parado); a intensidade do murmúrio; o locutor
# sem repetir; as passagens de carro longe do centro; e o orçamento de nós.
#
# O headless usa o driver de áudio dummy: `playing` funciona, mas não há som. O teste
# confere estados, contadores e volumes-alvo.

const LIGHT_ATTACK: AttackData = preload("res://data/combat/light_1.tres")
const HEAVY_ATTACK: AttackData = preload("res://data/combat/heavy_1.tres")
const HURTBOX := "res://scripts/combat/hurtbox.gd"
const AMBIENCE_SCRIPT := "res://scripts/world/plaza_ambience.gd"
const STAND_SCRIPT := "res://scripts/world/crowd_stand.gd"
const FOLDER := "res://assets/audio/ambience/"
const SOUNDS: PackedStringArray = [
	"traffic_loop", "car_pass_1", "car_pass_2", "horn_1", "horn_2",
	"crowd_loop", "crowd_cheer_1", "crowd_cheer_2", "crowd_applause",
	"shutter_1", "shutter_2", "shutter_3",
	"announcer_1", "announcer_2", "announcer_3", "announcer_4", "announcer_5", "announcer_6",
	"announcer_hype_1", "announcer_hype_2",
]
const LOOPS: PackedStringArray = ["traffic_loop", "crowd_loop"]
## Duração esperada de cada tipo (s), da tabela do briefing, com folga de 0,05 s.
const LENGTHS: Dictionary[String, Vector2] = {
	"traffic_loop": Vector2(18.0, 22.0), "car_pass": Vector2(2.0, 3.0), "horn": Vector2(0.3, 0.6),
	"crowd_loop": Vector2(10.0, 14.0), "crowd_cheer": Vector2(2.5, 3.5), "crowd_applause": Vector2(1.2, 1.8),
	"shutter": Vector2(0.02, 0.15), "announcer_hype": Vector2(1.5, 3.0), "announcer": Vector2(1.2, 3.0),
}
const MAX_BYTES: int = 6_000_000
## −1 dBFS em amostras de 16 bits.
const PEAK_LIMIT: float = 0.8913 * 32768.0
const PROBE: int = 2205  # 50 ms
const MAX_NODES: int = 20

# Sem tipos PlazaAmbience/CrowdStand/PlayerController/StyleRank/LiveScreen aqui: o script
# de teste compila antes dos autoloads, e eles dependem do Trust (pelo PlayerController).
var _failed: bool = false
var _stands: Array[Node3D] = []


func _initialize() -> void:
	create_timer(90.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	Engine.time_scale = 1.0
	_check(false, "o teste do som ambiente excedeu 90 s")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _run() -> void:
	_check_files()
	var grunt_script: Script = load("res://scripts/enemies/enemy_grunt.gd")
	grunt_script.set(&"calm", true)
	var arena := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	var ambience := arena.get_node_or_null("PlazaAmbience") as Node3D
	_check(ambience != null and ambience.get_script() != null
			and (ambience.get_script() as Script).resource_path == AMBIENCE_SCRIPT,
			"a Arena tem um PlazaAmbience filho da raiz")
	if ambience == null:
		quit(1)
		return
	var crowd := arena.get_node_or_null("Crowd")
	if crowd != null:
		for node: Node in crowd.get_children():
			if node.get_script() != null and (node.get_script() as Script).resource_path == STAND_SCRIPT:
				_stands.append(node as Node3D)
	# A busca do público, do telão e da nota é adiada; a colisão entra depois de passos de física.
	for i: int in 4:
		await physics_frame
	await process_frame
	var player := arena.get_node("Player") as Node3D
	var nodes := ambience.find_children("*", "", true, false).size()

	_check_assembly(ambience, arena)
	await _check_reactions(ambience, player, arena)
	await _check_intensity(ambience, player)
	_check_announcer(ambience)
	_check_street(ambience)
	var after := ambience.find_children("*", "", true, false).size()
	_check(nodes <= MAX_NODES, "o PlazaAmbience adiciona %d nós (no máximo %d)" % [nodes, MAX_NODES])
	_check(after == nodes, "tocar sons não cria nós (%d antes, %d depois)" % [nodes, after])
	grunt_script.set(&"calm", false)
	quit(1 if _failed else 0)


# --- arquivos ------------------------------------------------------------------------------

func _check_files() -> void:
	var total := 0
	var dir := DirAccess.open(FOLDER)
	_check(dir != null, "a pasta %s existe" % FOLDER)
	if dir == null:
		return
	for file: String in dir.get_files():
		if file.ends_with(".wav"):
			total += FileAccess.get_file_as_bytes(FOLDER + file).size()
	_check(total > 0 and total <= MAX_BYTES, "a pasta tem %.2f MB de WAV (no máximo %.0f)" % [total / 1e6, MAX_BYTES / 1e6])

	var missing := ""
	var format := ""
	var loud := ""
	var lengths := ""
	var worst := 0.0
	for sound: String in SOUNDS:
		var path := FOLDER + sound + ".wav"
		var stream: AudioStreamWAV = load(path) as AudioStreamWAV if ResourceLoader.exists(path) else null
		if stream == null:
			missing += " " + sound
			continue
		var wav := _read_wav(path)
		if stream.mix_rate != 44100 or stream.stereo or int(wav.get("rate", 0)) != 44100 \
				or int(wav.get("channels", 0)) != 1 or int(wav.get("bits", 0)) != 16:
			format += " " + sound
		var pcm: PackedByteArray = wav.get("data", PackedByteArray())
		var peak := 0
		for i: int in range(0, pcm.size() - 1, 2):
			peak = maxi(peak, absi(pcm.decode_s16(i)))
		worst = maxf(worst, peak)
		if peak > PEAK_LIMIT:
			loud += " %s (%.2f dBFS)" % [sound, linear_to_db(peak / 32768.0)]
		var seconds := pcm.size() / 2.0 / 44100.0
		var wanted := _wanted_length(sound)
		if seconds < wanted.x - 0.05 or seconds > wanted.y + 0.05:
			lengths += " %s (%.2f s)" % [sound, seconds]
		if sound in LOOPS:
			_check_seam(sound, pcm)
	_check(missing.is_empty(), "os %d WAV da tabela existem e abrem como AudioStreamWAV%s" % [SOUNDS.size(), missing])
	_check(format.is_empty(), "todos em 44,1 kHz, mono, 16 bits%s" % format)
	_check(loud.is_empty(), "pico de todos ≤ −1 dBFS (o mais alto: %.2f dBFS)%s" % [linear_to_db(worst / 32768.0), loud])
	_check(lengths.is_empty(), "durações dentro da tabela do briefing%s" % lengths)


## A emenda do laço não estala: o salto da última para a primeira amostra é um passo
## comum do sinal (até 4 desvios-padrão do passo entre amostras, e menos de 5 % da escala),
## e o RMS dos 50 ms finais fica a menos de 3 dB do dos 50 ms iniciais.
func _check_seam(sound: String, pcm: PackedByteArray) -> void:
	var count := pcm.size() / 2
	var steps := 0.0
	var previous := pcm.decode_s16(0)
	for i: int in range(1, count):
		var value := pcm.decode_s16(i * 2)
		steps += float(value - previous) * float(value - previous)
		previous = value
	var step := sqrt(steps / (count - 1))
	var jump := absf(pcm.decode_s16((count - 1) * 2) - pcm.decode_s16(0))
	var head := 0.0
	var tail := 0.0
	for i: int in PROBE:
		head += pow(pcm.decode_s16(i * 2), 2.0)
		tail += pow(pcm.decode_s16((count - PROBE + i) * 2), 2.0)
	var gap := absf(10.0 * log(tail / maxf(head, 1.0)) / log(10.0))
	_check(jump <= 4.0 * step and jump < 0.05 * 32768.0,
			"%s: a emenda salta %.0f (passo típico %.0f)" % [sound, jump, step])
	_check(gap < 3.0, "%s: RMS dos 50 ms finais a %.2f dB dos 50 ms iniciais" % [sound, gap])


func _wanted_length(sound: String) -> Vector2:
	var best := ""
	for prefix: String in LENGTHS:
		if sound.begins_with(prefix) and prefix.length() > best.length():
			best = prefix
	return LENGTHS.get(best, Vector2(0.0, 1000.0))


## Lê o WAV fonte com FileAccess (o projeto roda com os arquivos fonte).
func _read_wav(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	var info := {}
	if bytes.size() < 12 or bytes.slice(0, 4).get_string_from_ascii() != "RIFF" \
			or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return info
	var at := 12
	while at + 8 <= bytes.size():
		var id := bytes.slice(at, at + 4).get_string_from_ascii()
		var size := bytes.decode_u32(at + 4)
		var body := at + 8
		if id == "fmt ":
			info["channels"] = bytes.decode_u16(body + 2)
			info["rate"] = bytes.decode_u32(body + 4)
			info["bits"] = bytes.decode_u16(body + 14)
		elif id == "data":
			info["data"] = bytes.slice(body, body + size)
		at = body + size + (size & 1)
	return info


# --- montagem ------------------------------------------------------------------------------

func _check_assembly(ambience: Node3D, arena: Node) -> void:
	var murmurs: Array[AudioStreamPlayer3D] = []
	var traffic: Array[AudioStreamPlayer3D] = []
	for node: Node in ambience.find_children("*", "AudioStreamPlayer3D", true, false):
		var player := node as AudioStreamPlayer3D
		var path := player.stream.resource_path if player.stream != null else ""
		if path.ends_with("/crowd_loop.wav"):
			murmurs.append(player)
		elif path.ends_with("/traffic_loop.wav"):
			traffic.append(player)
	_check(_stands.size() == 3 and murmurs.size() == _stands.size(),
			"um murmúrio por CrowdStand (%d murmúrios, %d trechos)" % [murmurs.size(), _stands.size()])
	var starts: Array[float] = []
	for stand: Node3D in _stands:
		var center := stand.to_global(Vector3(0.0, 0.0, -(int(stand.get(&"rows")) - 1) * float(stand.get(&"row_gap")) * 0.5))
		var nearest: AudioStreamPlayer3D = null
		for player: AudioStreamPlayer3D in murmurs:
			if nearest == null or player.global_position.distance_to(center) < nearest.global_position.distance_to(center):
				nearest = player
		var distance := nearest.global_position.distance_to(center) if nearest != null else INF
		_check(distance < 2.0 and nearest.playing and _looping(nearest.stream),
				"%s: murmúrio a %.2f m do centro do trecho, tocando e em laço" % [stand.name, distance])
		if nearest != null:
			starts.append(nearest.get_playback_position())
	var closest := INF
	if murmurs.size() > 0:
		var length := murmurs[0].stream.get_length()
		for i: int in starts.size():
			for j: int in range(i + 1, starts.size()):
				var apart := fposmod(starts[i] - starts[j], length)
				closest = minf(closest, minf(apart, length - apart))
	_check(closest > 1.0, "os murmúrios tocam pontos diferentes do laço (os mais próximos a %.2f s)" % closest)

	var playing := 0
	for player: AudioStreamPlayer3D in traffic:
		if player.playing and _looping(player.stream):
			playing += 1
	_check(traffic.size() == 2 and playing == 2, "dois laços de trânsito tocando (%d de %d)" % [playing, traffic.size()])

	var announcer := ambience.get_node_or_null("Announcer") as AudioStreamPlayer3D
	var screens := arena.find_children("*", "LiveScreen", true, false)
	var gap := INF
	if announcer != null and not screens.is_empty():
		gap = announcer.global_position.distance_to((screens[0] as Node3D).global_position)
	_check(gap < 3.0, "o locutor fala a %.2f m do telão ao vivo" % gap)


func _looping(stream: AudioStream) -> bool:
	var wav := stream as AudioStreamWAV
	if wav == null or wav.loop_mode != AudioStreamWAV.LOOP_FORWARD or wav.loop_begin != 0:
		return false
	var info := _read_wav(wav.resource_path)
	if not info.has("data"):
		return false
	var frames := (info["data"] as PackedByteArray).size() / (2 * int(info.get("channels", 1)))
	return absi(wav.loop_end - frames) <= 1


# --- reações -------------------------------------------------------------------------------

func _check_reactions(ambience: Node3D, player: Node3D, arena: Node) -> void:
	# Grito: os três trechos soltam `roared` no mesmo quadro.
	var cheers := int(ambience.get(&"cheers"))
	var hype := int(ambience.get(&"hype_lines"))
	_stands[0].emit_signal(&"roared")
	_stands[0].emit_signal(&"roared")
	for stand: Node3D in _stands:
		stand.emit_signal(&"roared")
	_check(int(ambience.get(&"cheers")) - cheers == 3,
			"roared nos três trechos no mesmo quadro, o primeiro três vezes: %d gritos (3, um por trecho)" % (int(ambience.get(&"cheers")) - cheers))
	var shouting := 0
	for node: Node in ambience.find_children("*", "AudioStreamPlayer3D", true, false):
		var source := node as AudioStreamPlayer3D
		if source.playing and source.stream != null and source.stream.resource_path.contains("/crowd_cheer_"):
			shouting += 1
	_check(shouting == 3, "três players de grito tocando, um por trecho (%d)" % shouting)
	await _wait_real(0.7)
	for stand: Node3D in _stands:
		stand.emit_signal(&"roared")
	await _wait_real(1.2)
	_check(int(ambience.get(&"cheers")) - cheers == 3, "grito de novo 0,7 s depois: nada novo (%d gritos)" % (int(ambience.get(&"cheers")) - cheers))
	_check(int(ambience.get(&"hype_lines")) - hype == 1,
			"uma frase empolgada do locutor depois do grito (%d)" % (int(ambience.get(&"hype_lines")) - hype))
	_check(String(ambience.call(&"last_line")).begins_with("announcer_hype_"),
			"a última frase é empolgada (%s)" % ambience.call(&"last_line"))

	# Golpes perto do trecho norte (a 11 m da faixa), com o tempo do jogo parado.
	var north := _stand("North")
	var target := (load(HURTBOX) as GDScript).new() as Node3D
	arena.add_child(target)
	target.global_position = north.to_global(Vector3(0.0, 1.0, 12.0))
	var claps := int(ambience.get(&"applause"))
	var clicks := int(ambience.get(&"shutters"))
	Engine.time_scale = 0.0
	player.emit_signal(&"attack_hit", LIGHT_ATTACK, target)
	await _wait_real(0.6)
	_check(int(ambience.get(&"applause")) == claps and int(ambience.get(&"shutters")) == clicks,
			"golpe leve: nem aplauso nem clique")

	var started := Time.get_ticks_usec()
	player.emit_signal(&"attack_hit", HEAVY_ATTACK, target)
	player.emit_signal(&"attack_hit", HEAVY_ATTACK, target)
	var early := int(ambience.get(&"applause")) == claps
	var clapped_at := -1.0
	var deadline := started + 600_000
	while Time.get_ticks_usec() < deadline:
		await process_frame
		if clapped_at < 0.0 and int(ambience.get(&"applause")) > claps:
			clapped_at = (Time.get_ticks_usec() - started) / 1000.0
	var new_claps := int(ambience.get(&"applause")) - claps
	var new_clicks := int(ambience.get(&"shutters")) - clicks
	_check(early and new_claps == 1 and clapped_at >= 140.0,
			"golpe forte (dois alvos no mesmo quadro): um aplauso, aos %.0f ms, com o tempo do jogo parado" % clapped_at)
	_check(new_clicks >= 3 and new_clicks <= 6, "golpe forte: %d cliques de celular em 0,6 s (3 a 6)" % new_clicks)

	# Outro golpe forte 0,6 s depois: cliques de novo, mas aplauso só a cada 1,5 s.
	clicks = int(ambience.get(&"shutters"))
	player.emit_signal(&"attack_hit", HEAVY_ATTACK, target)
	await _wait_real(0.6)
	_check(int(ambience.get(&"applause")) - claps == 1 and int(ambience.get(&"shutters")) - clicks >= 3,
			"golpe forte 0,6 s depois: mais %d cliques e nenhum aplauso novo" % (int(ambience.get(&"shutters")) - clicks))
	Engine.time_scale = 1.0
	target.queue_free()


# --- intensidade ---------------------------------------------------------------------------

func _check_intensity(ambience: Node3D, player: Node3D) -> void:
	var style: Node = null
	var found := root.find_children("*", "StyleRank", true, false)
	if not found.is_empty():
		style = found[0]
	_check(style != null, "a Arena tem um StyleRank")
	if style == null:
		return
	# O locutor falando baixa o murmúrio: espera a frase empolgada acabar.
	await _wait_quiet(ambience)
	style.set(&"points", 0.0)
	var north := _index(ambience, "North")
	var east := _index(ambience, "East")
	var base := float(ambience.get(&"crowd_db"))

	_place(player, _stand("North").to_global(Vector3(0.0, 0.05, 5.0)))
	await physics_frame
	await physics_frame
	var north_db := float(ambience.call(&"crowd_target_db", north))
	var east_db := float(ambience.call(&"crowd_target_db", east))
	_check(north_db - east_db >= 4.0,
			"herói a 5 m do trecho norte: alvo do norte %.1f dB, do leste %.1f dB (≥ 4 dB acima)" % [north_db, east_db])
	await _wait_real(2.0)
	var murmur := ambience.call(&"crowd_player", north) as AudioStreamPlayer3D
	_check(absf(murmur.volume_db - north_db) < 0.5,
			"em 2 s o volume do murmúrio norte chega ao alvo (%.2f de %.2f dB)" % [murmur.volume_db, north_db])
	# Luta na faixa e nota SSS: o murmúrio para no teto, abaixo dos golpes.
	style.set(&"points", float(style.get(&"points_per_rank")) * 7.5)
	var capped := float(ambience.call(&"crowd_target_db", north))
	_check(int(style.call(&"rank")) == 7 and capped <= float(ambience.get(&"crowd_max_db")) + 0.01,
			"luta na faixa com nota SSS: o murmúrio para no teto (%.1f dB, teto %.1f)" % [capped, float(ambience.get(&"crowd_max_db"))])
	style.set(&"points", 0.0)

	_place(player, Vector3(0.0, 0.05, 8.0))
	await physics_frame
	await physics_frame
	var points: float = style.get(&"points_per_rank")
	style.set(&"points", points * 3.6)
	var raised := true
	var boost := 0.0
	for i: int in int(ambience.call(&"stand_count")):
		boost = float(ambience.call(&"crowd_target_db", i)) - base
		raised = raised and boost >= 1.5 and boost <= 4.0
	_check(int(style.call(&"rank")) == 4 and raised, "nota A: todos os murmúrios sobem (+%.1f dB, até +4)" % boost)
	style.set(&"points", 0.0)
	var flat := true
	var worst := 0.0
	for i: int in int(ambience.call(&"stand_count")):
		var gap := float(ambience.call(&"crowd_target_db", i)) - base
		worst = maxf(worst, absf(gap))
		flat = flat and absf(gap) < 0.01
	_check(flat, "herói perto do centro da praça (onde nasce) e nota zerada: todos no volume base (%.1f dB, maior diferença %.2f)" % [base, worst])

	ambience.call(&"speak", false)
	var ducked := true
	for i: int in int(ambience.call(&"stand_count")):
		ducked = ducked and absf(float(ambience.call(&"crowd_target_db", i)) - (base - float(ambience.get(&"duck_db")))) < 0.01
	_check(bool(ambience.call(&"is_speaking")) and ducked, "com o locutor falando, o murmúrio baixa %.0f dB" % float(ambience.get(&"duck_db")))


# --- locutor e trânsito --------------------------------------------------------------------

func _check_announcer(ambience: Node3D) -> void:
	var lines := int(ambience.get(&"lines"))
	var previous := ""
	var repeats := 0
	var normal := true
	var seen: Dictionary[String, bool] = {}
	for i: int in 10:
		ambience.call(&"speak", false)
		var line := String(ambience.call(&"last_line"))
		if line == previous:
			repeats += 1
		normal = normal and line.begins_with("announcer_") and not line.begins_with("announcer_hype_")
		seen[line] = true
		previous = line
	_check(repeats == 0 and normal and int(ambience.get(&"lines")) - lines == 10,
			"dez speak(false) seguidos: frases normais, nenhuma igual à anterior (%d diferentes)" % seen.size())
	var announcer := ambience.get_node("Announcer") as AudioStreamPlayer3D
	_check(announcer.playing and announcer.stream != null and announcer.stream.resource_path.ends_with("/" + previous),
			"o player do telão toca a última frase (%s)" % previous)


func _check_street(ambience: Node3D) -> void:
	var nearest := INF
	var center := ambience.global_position
	for i: int in 40:
		var spot: Vector3 = ambience.call(&"traffic_event")
		nearest = minf(nearest, Vector2(spot.x - center.x, spot.z - center.z).length())
	_check(nearest > 25.0, "40 carros e buzinas, todos a mais de 25 m do centro da praça (o mais perto a %.1f m)" % nearest)


# --- utilidades ----------------------------------------------------------------------------

func _place(player: Node3D, spot: Vector3) -> void:
	player.global_position = spot
	player.set(&"velocity", Vector3.ZERO)
	player.reset_physics_interpolation()


# Espera em tempo real (funciona com Engine.time_scale = 0).
func _wait_real(seconds: float) -> void:
	var deadline := Time.get_ticks_usec() + int(seconds * 1_000_000.0)
	while Time.get_ticks_usec() < deadline:
		await process_frame


func _wait_quiet(ambience: Node3D) -> void:
	var deadline := Time.get_ticks_usec() + 5_000_000
	while bool(ambience.call(&"is_speaking")) and Time.get_ticks_usec() < deadline:
		await process_frame
	_check(not bool(ambience.call(&"is_speaking")), "a frase do locutor acaba sozinha")


func _index(ambience: Node3D, stand_name: String) -> int:
	for i: int in int(ambience.call(&"stand_count")):
		if (ambience.call(&"crowd_stand", i) as Node).name == stand_name:
			return i
	return -1


func _stand(stand_name: String) -> Node3D:
	for stand: Node3D in _stands:
		if stand.name == stand_name:
			return stand
	return null
