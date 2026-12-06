class_name CrowdStand
extends Node3D

# Público da praça (tarefa 050): um trecho de figurantes ao longo do eixo X local,
# atrás de uma faixa de isolamento. O público fica no Z local negativo e olha para
# +Z (a praça). Aplaudem e balançam parados, fotografam os golpes fortes, fogem
# quando a luta chega perto e voltam depois; com nota de estilo alta, a torcida
# inteira pula de braços para cima.
#
# Cada figurante é uma instância de um MultiMesh (sem nós por figurante), desenhada
# e animada no crowd_figure.gdshader. O script só escreve no MultiMesh quando um
# estado muda e, a cada quadro, a posição de quem está fugindo ou voltando.
#
# Relógio: tempo real sem as pausas (como o flash dos drones, o hitstop não atrasa
# a foto). O mesmo relógio vai para o shader no uniform `clock`.

## Fez a torcida gritar: a nota de estilo chegou em `cheer_rank` (o som fica para a
## tarefa de som ambiente). Cada trecho emite o seu: quem ouve vários trechos
## deduplica (são três na Arena).
signal roared

enum State { IDLE, CLAP, PHOTO, FLEE, RETURN, CHEER }

const SHADER := preload("res://shaders/crowd_figure.gdshader")
const TOON := preload("res://shaders/toon.gdshader")
const PROP_NONE: int = 0
const PROP_PHONE: int = 1
const PROP_SIGN: int = 2
## O quad do figurante: braços erguidos e cartaz acima da cabeça de quem tem 1,85 m
## chegam a 2,3 m.
const FIGURE_SIZE := Vector2(1.2, 2.4)
## O quad desce isto abaixo do chão: o contorno da sola não é cortado na borda.
const FIGURE_SINK: float = 0.1
## Período do relógio mandado ao shader (fmod): a virada salta as senoides, então
## fica rara; uma hora ainda tem precisão de sobra num float.
const CLOCK_WRAP: float = 3600.0
const JITTER: float = 0.25
const CLAP_TIME: float = 1.2
const PHOTO_TIME: float = 1.5
const PHOTO_RANGE: float = 30.0
const CLAP_SHARE: float = 0.3
const MAX_PHOTO_DELAY_USEC: int = 200_000
const MIN_CLAP_DELAY_USEC: int = 50_000
const MAX_CLAP_DELAY_USEC: int = 350_000
## Golpe em grupo: o attack_hit sai uma vez por alvo, mas a leva de fotos é uma só.
const BURST_WINDOW_USEC: int = 150_000
const RANK_POLL_USEC: int = 250_000
## Sem StyleRank no herói: procura na árvore inteira, mas bem menos vezes.
const RANK_SEARCH_USEC: int = 2_000_000
const RUN_SPEED: float = 5.5
const WALK_SPEED: float = 1.8
## Herói colado: refaz a fuga no máximo a cada tanto, para não lançar raio todo quadro.
const PANIC_COOLDOWN: float = 0.3
const WALL_CLEARANCE: float = 0.45
## Fim da fuga com a ameaça ainda perto de casa: espera mais isto antes de voltar.
const HOLD_TIME: float = 0.5
## Folga além do espaço pessoal para a volta não esbarrar de novo na ameaça.
const HOLD_MARGIN: float = 1.0
## Inimigos também espantam o público; a lista deles é refeita só a cada tanto.
const ENEMY_SCAN_USEC: int = 250_000
## Alturas dos raios da fuga: banco e lixeira (baixo) e paredes e grades (alto).
const RAY_HEIGHTS: Array[float] = [0.45, 1.2]
## Quanto a fuga pode sair das pontas do trecho.
const MAX_SPILL: float = 3.0
const POST_STEP: float = 3.0
const POST_HEIGHT: float = 1.1
const TAPE_TOP: float = 1.0
const TAPE_WIDTH: float = 0.1
const TAPE_TEXT: String = "ÁREA DA TRANSMISSÃO"
const TAPE_YELLOW := Color(0.98, 0.78, 0.12)
const POST_STEEL := Color(0.30, 0.33, 0.40)
const POST_BASE := Color(0.13, 0.14, 0.19)

@export var length: float = 20.0
@export_range(1, 6) var rows: int = 2
@export var spacing: float = 1.2
@export var row_gap: float = 1.1
@export var random_seed: int = 0
## A faixa fica em z = +tape_offset; a primeira fila, em z = 0.
@export var tape_offset: float = 1.0
@export var flee_radius: float = 6.0
@export var flee_distance: float = 3.0
@export var flee_time: float = 2.5
@export var personal_space: float = 2.0
## Índice em StyleRank.RANKS (5 = S).
@export var cheer_rank: int = 5
## Fração dos figurantes a menos de 30 m que fotografa num golpe forte.
@export_range(0.0, 1.0) var photo_share: float = 0.25
## O mesmo corte de golpe forte dos drones.
@export var heavy_shake: float = 0.10
@export_flags_3d_physics var collision_mask: int = 1

## Só para o teste: quantas vezes o script escreveu no MultiMesh.
var multimesh_writes: int = 0

var _figures: MultiMeshInstance3D
var _multimesh: MultiMesh
var _material: ShaderMaterial
var _home := PackedVector3Array()
var _position := PackedVector3Array()
var _target := PackedVector3Array()
var _state := PackedInt32Array()
var _prop := PackedInt32Array()
var _visual := PackedFloat32Array()
var _phase := PackedFloat32Array()
var _start := PackedFloat64Array()
var _until := PackedFloat64Array()
var _calm_at := PackedFloat64Array()
## Índices em CLAP, PHOTO, FLEE ou RETURN: os únicos que o _process visita.
var _busy: Dictionary[int, bool] = {}
## Reação marcada para depois: índice → [instante em µs, estado].
var _queue: Dictionary[int, Array] = {}
var _player: PlayerController
var _style: StyleRank
var _cheering: bool = false
var _last_burst: int = -BURST_WINDOW_USEC
var _next_poll: int = 0
var _next_search: int = 0
var _next_enemy_scan: int = 0
var _enemies: Array[Node3D] = []
## Herói e inimigos dentro do alcance do trecho, em coordenadas locais (física).
var _threats := PackedVector3Array()
var _last_now: float = 0.0
var _paused_usec: int = 0
var _paused_at: int = 0


func _ready() -> void:
	_build_figures()
	_build_tape()
	_find_player()
	_last_now = _now()


## Quantos figurantes o trecho tem.
func figure_count() -> int:
	return _state.size()


## Estado do figurante `index` (um valor de State).
func figure_state(index: int) -> int:
	return _state[index]


## Posição global do figurante `index`, nos pés.
func figure_position(index: int) -> Vector3:
	return to_global(_position[index])


## Lugar do figurante `index` atrás da faixa, global e nos pés.
func home_position(index: int) -> Vector3:
	return to_global(_home[index])


func _process(_delta: float) -> void:
	var now_usec := _now_usec()
	var now := now_usec / 1_000_000.0
	# Passo em tempo real: o figurante continua correndo no hitstop, como o flash dos drones.
	var step := clampf(now - _last_now, 0.0, 0.1)
	_last_now = now
	if not _queue.is_empty():
		_run_queue(now_usec, now)
	if not _busy.is_empty():
		for index: int in _busy.keys():
			_advance(index, now, step)
	if now_usec >= _next_poll:
		_next_poll = now_usec + RANK_POLL_USEC
		_poll_rank(now_usec, now)
	_material.set_shader_parameter(&"clock", fmod(now, CLOCK_WRAP))


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_find_player()
	# Herói ou inimigo colado num figurante: ele foge, como num golpe.
	_gather_threats()
	if _threats.is_empty():
		return
	var now := _now()
	for threat: Vector3 in _threats:
		for index: int in _state.size():
			if _flat_distance(_position[index], threat) >= personal_space:
				continue
			if _state[index] == State.FLEE and now < _calm_at[index]:
				continue
			_start_flee(index, threat, now)


## Herói e inimigos perto do trecho, em coordenadas locais. A lista de inimigos é
## refeita a cada `ENEMY_SCAN_USEC`; as posições, a cada passo.
func _gather_threats() -> void:
	_threats.clear()
	var now_usec := _now_usec()
	if now_usec >= _next_enemy_scan:
		_next_enemy_scan = now_usec + ENEMY_SCAN_USEC
		_enemies.clear()
		for node: Node in get_tree().get_nodes_in_group(&"enemies"):
			if node is Node3D:
				_enemies.append(node as Node3D)
	if is_instance_valid(_player):
		_add_threat(_player.global_position)
	for enemy: Node3D in _enemies:
		if is_instance_valid(enemy) and enemy.is_inside_tree():
			_add_threat(enemy.global_position)


func _add_threat(point: Vector3) -> void:
	var local := to_local(point)
	var margin := personal_space + MAX_SPILL
	if absf(local.x) > length * 0.5 + margin or local.z > personal_space \
			or local.z < -(rows - 1) * row_gap - flee_distance - margin or local.y > 2.5:
		return
	_threats.append(local)


## Alguma ameaça a menos de `radius` de `point` (local, no plano XZ)?
func _threat_near(point: Vector3, radius: float) -> bool:
	for threat: Vector3 in _threats:
		if _flat_distance(point, threat) < radius:
			return true
	return false


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED:
			_paused_at = Time.get_ticks_usec()
		NOTIFICATION_UNPAUSED:
			_paused_usec += Time.get_ticks_usec() - _paused_at


# --- montagem ------------------------------------------------------------------

func _build_figures() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var per_row := maxi(1, floori(length / spacing))
	var count := per_row * rows

	var quad := QuadMesh.new()
	quad.size = FIGURE_SIZE + Vector2(0.0, FIGURE_SINK)
	quad.center_offset = Vector3(0.0, (FIGURE_SIZE.y - FIGURE_SINK) * 0.5, 0.0)
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_custom_data = true
	_multimesh.mesh = quad
	_multimesh.instance_count = count
	# O quad gira no shader para a câmera e o figurante foge para fora do lugar:
	# a caixa cobre o trecho inteiro, com folga, para nada sumir na borda da tela.
	var depth := (rows - 1) * row_gap + flee_distance + JITTER + 1.0
	_multimesh.custom_aabb = AABB(Vector3(-length * 0.5 - MAX_SPILL - 1.0, -0.5 - FIGURE_SINK, -depth),
			Vector3(length + (MAX_SPILL + 1.0) * 2.0, FIGURE_SIZE.y + 1.0, depth + 1.0))

	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"photo_time", PHOTO_TIME)
	_material.set_shader_parameter(&"clock_wrap", CLOCK_WRAP)
	_figures = MultiMeshInstance3D.new()
	_figures.name = "Figures"
	_figures.multimesh = _multimesh
	_figures.material_override = _material
	_figures.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# As posições mudam no _process (tempo real): sem interpolação de física.
	_figures.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_figures)

	_home.resize(count)
	_state.resize(count)
	_prop.resize(count)
	_visual.resize(count)
	_phase.resize(count)
	_start.resize(count)
	_until.resize(count)
	_calm_at.resize(count)
	var index := 0
	for row: int in rows:
		# Filas desencontradas em meio espaço, para as cabeças não alinharem.
		var stagger := spacing * (0.25 if row % 2 == 1 else -0.25)
		for column: int in per_row:
			var x := (column - (per_row - 1) * 0.5) * spacing + stagger + rng.randf_range(-JITTER, JITTER)
			var z := minf(-row * row_gap + rng.randf_range(-JITTER, JITTER), 0.0)
			_home[index] = Vector3(x, 0.0, z)
			_visual[index] = rng.randf()
			_phase[index] = rng.randf()
			index += 1
	# Adereço em 1 de cada 4, metade celular e metade cartaz.
	var order: Array[int] = []
	for i: int in count:
		order.append(i)
	for i: int in range(count - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := order[i]
		order[i] = order[j]
		order[j] = swap
	for k: int in floori(count / 4.0):
		_prop[order[k]] = PROP_PHONE if k % 2 == 0 else PROP_SIGN

	_position = _home.duplicate()
	_target = _home.duplicate()
	var now := _now()
	for i: int in count:
		_state[i] = State.IDLE
		_start[i] = now
		# Parte inteira: o adereço; fração: a semente do visual.
		_visual[i] = float(_prop[i]) + _visual[i] * 0.98
		_write_transform(i)
		_write_custom(i)


func _build_tape() -> void:
	var tape := Node3D.new()
	tape.name = "Tape"
	add_child(tape)
	var segments := maxi(1, ceili(length / POST_STEP))
	var step := length / segments

	var pole := CylinderMesh.new()
	pole.top_radius = 0.025
	pole.bottom_radius = 0.025
	pole.height = POST_HEIGHT
	pole.radial_segments = 8
	pole.rings = 1
	var foot := CylinderMesh.new()
	foot.top_radius = 0.13
	foot.bottom_radius = 0.15
	foot.height = 0.04
	foot.radial_segments = 12
	foot.rings = 1
	var poles: Array[Transform3D] = []
	var feet: Array[Transform3D] = []
	for i: int in segments + 1:
		var x := -length * 0.5 + i * step
		poles.append(Transform3D(Basis.IDENTITY, Vector3(x, POST_HEIGHT * 0.5, tape_offset)))
		feet.append(Transform3D(Basis.IDENTITY, Vector3(x, 0.02, tape_offset)))
	_multimesh_node(tape, "Posts", pole, _toon(POST_STEEL), poles)
	_multimesh_node(tape, "PostFeet", foot, _toon(POST_BASE), feet)

	var band := BoxMesh.new()
	band.size = Vector3(length, TAPE_WIDTH, 0.01)
	var ribbon := MeshInstance3D.new()
	ribbon.name = "Ribbon"
	ribbon.mesh = band
	ribbon.material_override = _toon(TAPE_YELLOW)
	ribbon.position = Vector3(0.0, TAPE_TOP - TAPE_WIDTH * 0.5, tape_offset)
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tape.add_child(ribbon)

	# O texto no meio de um vão sim, outro não (~6 m), dos dois lados da fita.
	var font := ThemeDB.fallback_font
	var text_size := font.get_string_size(TAPE_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 96)
	var pixel := minf(0.9 / maxf(text_size.x, 1.0), TAPE_WIDTH * 0.7 / maxf(text_size.y, 1.0))
	for i: int in range(0, segments, 2):
		var x := -length * 0.5 + (i + 0.5) * step
		for face: float in [1.0, -1.0]:
			var label := Label3D.new()
			label.name = "Text"
			label.text = TAPE_TEXT
			label.font_size = 96
			label.outline_size = 0
			label.pixel_size = pixel
			label.modulate = Color(0.02, 0.02, 0.03)
			label.shaded = false
			label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
			label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			label.position = Vector3(x, TAPE_TOP - TAPE_WIDTH * 0.5, tape_offset + face * 0.008)
			label.rotation.y = 0.0 if face > 0.0 else PI
			tape.add_child(label, true)


func _multimesh_node(parent: Node3D, node_name: String, mesh: Mesh, material: Material,
		transforms: Array[Transform3D]) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i: int in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


func _toon(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TOON
	material.set_shader_parameter(&"albedo", color)
	material.set_shader_parameter(&"scenery", true)
	return material


# --- reações -------------------------------------------------------------------

func _find_player() -> void:
	_player = get_tree().get_first_node_in_group(&"player") as PlayerController
	if _player != null and not _player.attack_hit.is_connected(_on_attack_hit):
		_player.attack_hit.connect(_on_attack_hit)


func _on_attack_hit(attack: AttackData, target: Node3D) -> void:
	var point := global_position
	if is_instance_valid(target):
		point = target.global_position
	elif is_instance_valid(_player):
		point = _player.global_position
	var local_point := to_local(point)
	var now := _now()
	for index: int in _state.size():
		if _flat_distance(_position[index], local_point) < flee_radius:
			_start_flee(index, local_point, now)
	if attack == null or attack.screen_shake < heavy_shake:
		return
	var now_usec := _now_usec()
	if now_usec - _last_burst < BURST_WINDOW_USEC:
		return
	_last_burst = now_usec
	_react_to_heavy(local_point, now_usec)


## Golpe forte: `photo_share` de quem está a menos de 30 m fotografa e outros 30%
## aplaudem, cada um com um atraso pequeno em tempo real.
func _react_to_heavy(local_point: Vector3, now_usec: int) -> void:
	var in_range: Array[int] = []
	for index: int in _state.size():
		if _state[index] in [State.FLEE, State.RETURN, State.PHOTO] or _queue.has(index):
			continue
		if _flat_distance(_position[index], local_point) <= PHOTO_RANGE:
			in_range.append(index)
	if in_range.is_empty():
		return
	in_range.shuffle()
	var shooters := 0
	if photo_share > 0.0:
		shooters = maxi(1, roundi(in_range.size() * photo_share))
	var rest: Array[int] = []
	for index: int in in_range:
		# Quem segura o cartaz balança o cartaz em vez de fotografar.
		if shooters > 0 and _prop[index] != PROP_SIGN:
			_queue[index] = [now_usec + randi_range(0, MAX_PHOTO_DELAY_USEC), State.PHOTO]
			shooters -= 1
		elif _state[index] == State.IDLE:
			rest.append(index)
	for k: int in mini(roundi(in_range.size() * CLAP_SHARE), rest.size()):
		_queue[rest[k]] = [now_usec + randi_range(MIN_CLAP_DELAY_USEC, MAX_CLAP_DELAY_USEC), State.CLAP]


func _run_queue(now_usec: int, now: float) -> void:
	for index: int in _queue.keys():
		var entry: Array = _queue[index]
		if now_usec < int(entry[0]):
			continue
		_queue.erase(index)
		var wanted: int = entry[1]
		if _state[index] in [State.FLEE, State.RETURN]:
			continue
		if wanted == State.CLAP and _state[index] != State.IDLE:
			continue
		_until[index] = now + (PHOTO_TIME if wanted == State.PHOTO else CLAP_TIME)
		_set_state(index, wanted, now)


## Foge `flee_distance` m para longe de `from` (local), no plano XZ, sem passar da
## faixa e parando antes de um sólido.
func _start_flee(index: int, from: Vector3, now: float) -> void:
	var here := _position[index]
	var away := here - from
	away.y = 0.0
	away = away.normalized() if away.length_squared() > 0.0001 else Vector3.FORWARD
	var target := _clamp_spot(here + away * flee_distance)
	# A faixa, o fundo ou a ponta barram a fuga (golpe atrás do público, figurante já
	# encostado): corre de lado, e se esse lado também está barrado, para o outro.
	if _flat_distance(target, here) < flee_distance * 0.5:
		var side := signf(away.x) if absf(away.x) > 0.01 else (1.0 if index % 2 == 0 else -1.0)
		var sideways := _clamp_spot(target + Vector3(side * flee_distance, 0.0, 0.0))
		if _flat_distance(sideways, here) < flee_distance * 0.5:
			sideways = _clamp_spot(here - Vector3(side * flee_distance, 0.0, 0.0))
		target = sideways
	_target[index] = _clear_path(here, target)
	_until[index] = now + flee_time
	_calm_at[index] = now + PANIC_COOLDOWN
	_queue.erase(index)
	_set_state(index, State.FLEE, now)


## Dentro da área do trecho: atrás da faixa, sem fundo demais e sem sair muito das pontas.
func _clamp_spot(spot: Vector3) -> Vector3:
	spot.x = clampf(spot.x, -length * 0.5 - MAX_SPILL, length * 0.5 + MAX_SPILL)
	spot.z = clampf(spot.z, -(rows - 1) * row_gap - flee_distance - JITTER, 0.0)
	return spot


## Até onde dá para ir de `from` a `to` sem bater num sólido. Dois raios (banco e
## lixeira embaixo, parede em cima); personagens não barram.
func _clear_path(from: Vector3, to: Vector3) -> Vector3:
	if not is_inside_tree() or from.is_equal_approx(to):
		return to
	var space := get_world_3d().direct_space_state
	var reach := _flat_distance(from, to)
	for height: float in RAY_HEIGHTS:
		var lift := Vector3.UP * height
		var query := PhysicsRayQueryParameters3D.create(to_global(from + lift), to_global(to + lift), collision_mask)
		var skipped: Array[RID] = []
		for attempt: int in 4:
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				break
			if hit.collider is CharacterBody3D:
				skipped.append(hit.rid)
				query.exclude = skipped
				continue
			var contact := to_local(hit.position) - lift
			reach = minf(reach, maxf(_flat_distance(from, contact) - WALL_CLEARANCE, 0.0))
			break
	return from + (to - from).normalized() * reach


func _advance(index: int, now: float, step: float) -> void:
	match _state[index]:
		State.CLAP, State.PHOTO:
			if now >= _until[index]:
				_set_state(index, _base_state(), now)
		State.FLEE:
			_move(index, _target[index], RUN_SPEED * step)
			if now >= _until[index]:
				# Ameaça ainda perto de casa (herói parado na faixa): espera, senão a
				# volta esbarra nela e o figurante vai e vem como ioiô.
				if _threat_near(_home[index], personal_space + HOLD_MARGIN):
					_until[index] = now + HOLD_TIME
				else:
					_target[index] = _home[index]
					_set_state(index, State.RETURN, now)
		State.RETURN:
			if _move(index, _home[index], WALK_SPEED * step):
				_set_state(index, _base_state(), now)


## Anda até `goal`; devolve true ao chegar. Só escreve no MultiMesh se mexeu.
func _move(index: int, goal: Vector3, distance: float) -> bool:
	var here := _position[index]
	if here.is_equal_approx(goal):
		return true
	var next := here.move_toward(goal, distance)
	_position[index] = next
	_write_transform(index)
	return next.is_equal_approx(goal)


func _poll_rank(now_usec: int, now: float) -> void:
	if not is_instance_valid(_style):
		_style = null
		if is_instance_valid(_player):
			var mine := _player.find_children("*", "StyleRank", true, false)
			if not mine.is_empty():
				_style = mine[0] as StyleRank
		if _style == null and now_usec >= _next_search:
			_next_search = now_usec + RANK_SEARCH_USEC
			var found := get_tree().root.find_children("*", "StyleRank", true, false)
			if not found.is_empty():
				_style = found[0] as StyleRank
		if _style == null:
			return
	var loud := _style.rank() >= cheer_rank
	if loud == _cheering:
		return
	_cheering = loud
	for index: int in _state.size():
		var state := _state[index]
		# A foto em andamento termina (o golpe que levou a S é o mesmo que a disparou);
		# no fim, _base_state() já devolve CHEER.
		if state == State.FLEE or state == State.RETURN or state == State.PHOTO:
			continue
		if loud:
			_set_state(index, State.CHEER, now)
		elif state == State.CHEER:
			_set_state(index, State.IDLE, now)
	if loud:
		# A torcida substitui as palmas marcadas; as fotos continuam.
		for index: int in _queue.keys():
			if int(_queue[index][1]) == State.CLAP:
				_queue.erase(index)
		roared.emit()


func _base_state() -> int:
	return State.CHEER if _cheering else State.IDLE


func _set_state(index: int, state: int, now: float) -> void:
	if _state[index] == state:
		return
	_state[index] = state
	_start[index] = now
	if state == State.IDLE or state == State.CHEER:
		_busy.erase(index)
	else:
		_busy[index] = true
	_write_custom(index)


func _write_transform(index: int) -> void:
	_multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, _position[index]))
	multimesh_writes += 1


func _write_custom(index: int) -> void:
	_multimesh.set_instance_custom_data(index, Color(_visual[index], _phase[index],
			float(_state[index]), fmod(_start[index], CLOCK_WRAP)))
	multimesh_writes += 1


func _now_usec() -> int:
	return Time.get_ticks_usec() - _paused_usec


func _now() -> float:
	return _now_usec() / 1_000_000.0


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
