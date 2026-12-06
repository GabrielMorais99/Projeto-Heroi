class_name StreetLife
extends Node3D

# Detalhes da rua (tarefa 051): a praça parece viva mesmo sem luta. Tudo é montado
# aqui, em tempo de jogo, sem regenerar a cidade:
# - letreiros de neon que engasgam (e um quase queimado) e faixas de loja que piscam;
# - painéis de anúncio que passam por uma fila de propagandas, com troca de canal;
# - bueiros soltando vapor de nuvem chapada;
# - poucos folhetos voando com o vento;
# - papel picado: chuva sobre a praça e canhões no público quando a nota chega a S,
#   e outra rajada maior a cada nota acima.
#
# Relógio: o neon e os anúncios usam tempo real (Time.get_ticks_usec) sem as pausas,
# como o público, para não travarem no hitstop nem se juntarem depois de uma pausa.
# As partículas podem congelar no hitstop.
# Desempenho: o _process só escreve num material quando um estado muda.

const STEAM_SHADER := preload("res://shaders/street_steam.gdshader")
const PAPER_SHADER := preload("res://shaders/street_paper.gdshader")
const TOON := preload("res://shaders/toon.gdshader")
## Metal escuro do gerador da cidade (tools/build_hero_city.gd).
const METAL := Color(0.13, 0.14, 0.19)
const STEEL := Color(0.30, 0.33, 0.40)

# --- neon ------------------------------------------------------------------------
## Letreiro comum, o quase queimado e a faixa de loja.
const TUBE_SIGN: int = 0
const TUBE_DYING: int = 1
const TUBE_BAND: int = 2
## Um engasgo por janela de tempo, deslocado por sorteio dentro dela. De início a
## início: período ± jitter/2, então o letreiro comum fica aceso de 6 a 16 s.
const TUBE_PERIOD_USEC: Array[int] = [11_500_000, 2_000_000, 22_000_000]
const TUBE_JITTER_USEC: Array[int] = [4_600_000, 1_000_000, 8_000_000]
## Chance de o engasgo ter um apagão longo (só o quase queimado).
const TUBE_LONG_CHANCE: Array[float] = [0.0, 0.3, 0.0]
const MIN_TOGGLES: int = 3
const MAX_TOGGLES: int = 7
const MIN_SEGMENT_USEC: int = 30_000
const MAX_SEGMENT_USEC: int = 90_000
const MIN_LONG_OFF_USEC: int = 300_000
const MAX_LONG_OFF_USEC: int = 800_000
## Apagado: o tubo frio ainda aparece, nunca preto.
const DIM_GLOW: float = 0.22
const DIM_TEXT: float = 0.3
const DIM_LIGHT: float = 0.2
const LIGHT_REACH: float = 4.0

# --- anúncios ----------------------------------------------------------------------
const CHANNEL_MIN_USEC: int = 120_000
const CHANNEL_MAX_USEC: int = 180_000
## Tela clara da troca de canal.
# Clara, mas sem estourar no bloom: × energy 2,2 do screen.gdshader fica perto de 1.
const CHANNEL_TOP := Color(0.70, 0.72, 0.78)
const CHANNEL_BOTTOM := Color(0.55, 0.58, 0.66)
## Caixa do texto na tela, como o gerador: tamanho da tela × isto.
const TEXT_FIT := Vector2(0.86, 0.66)
## A fila: os anúncios de hoje de cada painel entram entre estes. [texto, topo, base]
## Topo saturado sem passar de ~0,85 por canal: a tela multiplica a cor por 2,2 e o
## texto branco precisa continuar legível no meio dela.
const NEW_ADS: Array[Array] = [
	["SEGURO ANTIVILÃO\nsua casa de pé amanhã", Color(0.26, 0.52, 0.86), Color(0.03, 0.07, 0.28)],
	["VOTE NO SEU HERÓI\nligue 0800-ÍNDICE", Color(0.72, 0.50, 0.10), Color(0.04, 0.08, 0.30)],
	["CAPA LAVADA EM 1 HORA\nLavanderia Relâmpago", Color(0.16, 0.70, 0.80), Color(0.02, 0.17, 0.27)],
	["ENERGÉTICO SUBIDA\npara quem quer o topo", Color(0.56, 0.80, 0.14), Color(0.07, 0.22, 0.04)],
	["ÓCULOS ANTIFLASH\nveja a luta sem piscar", Color(0.80, 0.38, 0.82), Color(0.17, 0.04, 0.28)],
	["BONECO OFICIAL DO Nº 1\nnas bancas", Color(0.86, 0.48, 0.14), Color(0.34, 0.08, 0.03)],
	["PLANTÃO 24H\nchame um herói", Color(0.84, 0.18, 0.18), Color(0.24, 0.02, 0.05)],
]

# --- vapor -------------------------------------------------------------------------
const GRATE_SIZE := Vector3(1.0, 0.03, 0.6)
const GRATE_BARS: int = 6
const STEAM_AMOUNT: int = 20
const STEAM_RATIO: float = 0.65
const STEAM_LIFETIME: float = 4.0
const PUFF_MIN_USEC: int = 6_000_000
const PUFF_MAX_USEC: int = 12_000_000
const PUFF_USEC: int = 1_000_000
const PUFF_SPEED: float = 1.35

# --- folhetos e papel picado ---------------------------------------------------------
const LEAFLET_SIZE := Vector2(0.21, 0.30)
const LEAFLET_AMOUNT: int = 12
const LEAFLET_LIFETIME: float = 14.0
const CONFETTI_SIZE := Vector2(0.06, 0.10)
const RAIN_AMOUNT: int = 2500
const RAIN_LIFETIME: float = 7.0
const RAIN_HEIGHT: float = 14.0
const RAIN_EMITTERS: int = 3
const CANNON_AMOUNT: int = 150
const CANNON_LIFETIME: float = 6.0
const CANNONS_PER_STAND: int = 2
## Nota S: 0,6 de RAIN_AMOUNT (1500 papéis); +0,2 a cada nota acima. Com os ~400 do
## briefing espalhados em 50 × 40 m, a câmera do jogo via meia dúzia de pontinhos.
const RAIN_RATIO_BASE: float = 0.6
const RAIN_RATIO_STEP: float = 0.2
## Os três trechos do público gritam no mesmo quadro: uma chuva só por subida.
const ROAR_DEDUP_USEC: int = 500_000
## Depois de uma comemoração, a nota oscilando em volta de S não repete a chuva nem
## os canhões antes disto (as subidas acima do pico, SS e SSS, ainda valem).
const CELEBRATE_COOLDOWN_USEC: int = 12_000_000
const RANK_POLL_USEC: int = 250_000

@export var city_path: NodePath = ^"../HeroCity"
@export var random_seed: int = 7
## Raio (no plano, a partir do centro da praça) dos letreiros que podem piscar. Os
## letreiros ficam na borda da cidade, a ~69 m: a 70 m só três entram; a 75 m são os
## dez que aparecem no fim das quatro avenidas.
@export var sign_radius: float = 75.0
@export var flicker_signs: int = 6
## Segundos entre trocas de anúncio em cada painel.
@export var ad_every: float = 9.0
## Bueiros, no chão (coordenadas locais deste nó): dois na avenida sul e dois nos
## cantos norte da praça, na frente das pontas do público.
@export var vents: Array[Vector3] = [
	Vector3(-14.0, 0.0, 17.0), Vector3(12.0, 0.0, 22.0),
	Vector3(-20.5, 0.0, -20.5), Vector3(20.5, 0.0, -20.5),
]
## Vento em m/s: leva o vapor, os folhetos e o papel picado.
@export var wind: Vector3 = Vector3(1.2, 0.0, 0.5)
## Índice em StyleRank.RANKS (5 = S).
@export var cheer_rank: int = 5

## Só para o teste: rajadas de chuva de papel picado disparadas (não sinais).
var bursts: int = 0

var _city: Node3D
var _center := Vector3.ZERO
# Neon: letreiros primeiro, depois as faixas de loja.
var _tube_nodes: Array[Node3D] = []
var _tube_kind := PackedInt32Array()
var _tube_seed := PackedInt32Array()
var _tube_albedo: Array[Color] = []
var _tube_materials: Array[ShaderMaterial] = []
var _tube_labels: Array[Array] = []
var _tube_label_colors: Array[Array] = []
var _tube_lights: Array[OmniLight3D] = []
var _tube_light_energy := PackedFloat32Array()
var _tube_lit: Array[bool] = []
var _sign_count: int = 0
var _dying: int = -1
# Anúncios.
var _ad_panels: Array[Node3D] = []
var _ad_labels: Array[Label3D] = []
var _ad_materials: Array[ShaderMaterial] = []
var _ad_boxes := PackedVector2Array()
var _ad_index := PackedInt32Array()
var _ad_next := PackedInt64Array()
var _ad_cut_until := PackedInt64Array()
var _ads: Array[Array] = []
# Vapor.
var _vent_nodes: Array[MeshInstance3D] = []
var _steam: Array[GPUParticles3D] = []
var _puff_next := PackedInt64Array()
var _puff_until := PackedInt64Array()
# Papel picado.
var _leaflets: GPUParticles3D
var _rain: Array[GPUParticles3D] = []
var _stands: Dictionary[CrowdStand, Array] = {}
var _fired_at: Dictionary[GPUParticles3D, int] = {}
## Emissores com papel ainda no ar: só ficam livres no `finished` (que respeita o
## hitstop e a pausa, ao contrário de um relógio).
var _airborne: Dictionary[GPUParticles3D, bool] = {}
var _last_rain: int = -ROAR_DEDUP_USEC
var _roar_at: int = -ROAR_DEDUP_USEC
var _roar_live: bool = false
var _last_celebration: int = -CELEBRATE_COOLDOWN_USEC
var _paused_usec: int = 0
var _paused_at: int = 0
var _style: StyleRank
var _peak: int = 0
var _next_poll: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = random_seed
	_city = get_node_or_null(city_path) as Node3D
	if _city != null:
		_center = _city.global_position
		_build_neon()
		_build_ads()
	_build_vents()
	_build_leaflets()
	_build_rain()
	get_tree().node_added.connect(_on_node_added)
	# Depois do _ready de todos (o público e o HUD vêm depois na cena).
	_scan_scene.call_deferred()


func _process(_delta: float) -> void:
	var now := _now_usec()
	refresh_tubes(now)
	_update_ads(now)
	_update_vents(now)
	if now >= _next_poll:
		_next_poll = now + RANK_POLL_USEC
		_poll_rank()


# --- API do teste --------------------------------------------------------------------

## Quantos letreiros (BladeSign) piscam. As faixas de loja vêm depois deles nos
## índices de `is_lit`, `sign_lit_at` e `tube_node`.
func flicker_count() -> int:
	return _sign_count


## Quantas faixas de loja (ShopBand) piscam.
func band_count() -> int:
	return _tube_nodes.size() - _sign_count


## Índice do letreiro quase queimado (−1 se não há letreiro).
func dying_index() -> int:
	return _dying


## O tubo `index` está aceso agora (o último estado escrito no material)?
func is_lit(index: int) -> bool:
	return _tube_lit[index]


## O BladeSign (ou a ShopBand) do tubo `index`.
func tube_node(index: int) -> Node3D:
	return _tube_nodes[index]


## O material próprio do tubo `index` (cópia do compartilhado da cidade).
func tube_material(index: int) -> ShaderMaterial:
	return _tube_materials[index]


## O tubo `index` está aceso no instante `t_usec`? Determinístico e puro: depende
## só do índice, da semente e do instante. Cada janela de TUBE_PERIOD_USEC tem um
## engasgo, deslocado por sorteio; o de uma janela pode invadir a seguinte.
func sign_lit_at(index: int, t_usec: int) -> bool:
	var kind := _tube_kind[index]
	var period: int = TUBE_PERIOD_USEC[kind]
	var slot := floori(float(t_usec) / period)
	return _lit_in_slot(index, kind, slot, t_usec) and _lit_in_slot(index, kind, slot - 1, t_usec)


## Escreve nos materiais o estado de todos os tubos no instante `t_usec` (o
## _process chama com o relógio real). Só toca no que mudou.
func refresh_tubes(t_usec: int) -> void:
	for index: int in _tube_nodes.size():
		var lit := sign_lit_at(index, t_usec)
		if lit != _tube_lit[index]:
			_apply_tube(index, lit)


## Quantos painéis de anúncio passam pela fila.
func ad_count() -> int:
	return _ad_panels.size()


## O grupo Ad* do painel `index`.
func ad_node(index: int) -> Node3D:
	return _ad_panels[index]


## O anúncio no ar no painel `index`.
func ad_text(index: int) -> String:
	return String(_ads[_ad_index[index]][0])


## Quantos anúncios a fila tem.
func ad_queue_size() -> int:
	return _ads.size()


## Força a próxima troca do painel `index` já, sem a pausa da troca de canal.
func advance_ad(index: int) -> void:
	_ad_cut_until[index] = 0
	_show_ad(index, (_ad_index[index] + 1) % _ads.size())
	_ad_next[index] = _now_usec() + int(ad_every * 1_000_000.0)


## Quantos bueiros.
func vent_count() -> int:
	return _vent_nodes.size()


## A grade do bueiro `index` (o vapor é o filho "Steam").
func vent_node(index: int) -> MeshInstance3D:
	return _vent_nodes[index]


## O emissor dos folhetos.
func leaflet_emitter() -> GPUParticles3D:
	return _leaflets


## Os emissores da chuva de papel picado, usados em rodízio.
func rain_emitters() -> Array[GPUParticles3D]:
	return _rain


## Os canhões de confete do trecho `stand`.
func cannons_of(stand: Node) -> Array:
	return _stands.get(stand, [])


# --- neon ----------------------------------------------------------------------------

func _build_neon() -> void:
	var signs: Array[Node3D] = []
	for node: Node in _city.find_children("BladeSign*", "Node3D", true, false):
		var sign_node := node as Node3D
		if _flat_distance(sign_node.global_position, _center) <= sign_radius and not _glows(sign_node).is_empty():
			signs.append(sign_node)
	var bands: Array[Node3D] = []
	for node: Node in _city.find_children("ShopBand*", "MeshInstance3D", true, false):
		var band := node as MeshInstance3D
		if _flat_distance(band.global_position, _center) <= sign_radius and band.material_override is ShaderMaterial:
			bands.append(band)
	var lights: Array[OmniLight3D] = []
	for node: Node in _city.find_children("NeonLight*", "OmniLight3D", true, false):
		lights.append(node as OmniLight3D)

	var picker := RandomNumberGenerator.new()
	picker.seed = random_seed
	_shuffle(signs, picker)
	_shuffle(bands, picker)
	_sign_count = mini(flicker_signs, signs.size())
	_dying = picker.randi_range(0, _sign_count - 1) if _sign_count > 0 else -1
	for k: int in _sign_count:
		_add_tube(signs[k], TUBE_DYING if k == _dying else TUBE_SIGN, lights)
	for k: int in mini(picker.randi_range(2, 3), bands.size()):
		_add_tube(bands[k], TUBE_BAND, lights)


func _add_tube(node: Node3D, kind: int, lights: Array[OmniLight3D]) -> void:
	var meshes: Array[MeshInstance3D] = []
	var labels: Array = []
	var colors: Array = []
	if kind == TUBE_BAND:
		meshes.append(node as MeshInstance3D)
	else:
		meshes = _glows(node)
		for child: Node in node.get_children():
			if child is Label3D and String(child.name).begins_with("Text"):
				labels.append(child)
				colors.append((child as Label3D).modulate)
	# Uma cópia por letreiro: o material da cidade é compartilhado pelo cache do
	# gerador, e mexer nele faria a cidade inteira piscar junto.
	var material := (meshes[0].material_override as ShaderMaterial).duplicate() as ShaderMaterial
	for mesh: MeshInstance3D in meshes:
		mesh.material_override = material
	var light: OmniLight3D = null
	var best := LIGHT_REACH
	for lamp: OmniLight3D in lights:
		var distance := lamp.global_position.distance_to(node.global_position)
		if distance < best:
			best = distance
			light = lamp
	_tube_nodes.append(node)
	_tube_kind.append(kind)
	_tube_seed.append(random_seed * 7919 + _tube_nodes.size() * 104_729)
	_tube_albedo.append(material.get_shader_parameter(&"albedo") as Color)
	_tube_materials.append(material)
	_tube_labels.append(labels)
	_tube_label_colors.append(colors)
	_tube_lights.append(light)
	_tube_light_energy.append(light.light_energy if light != null else 0.0)
	_tube_lit.append(true)


func _glows(sign_node: Node3D) -> Array[MeshInstance3D]:
	var glows: Array[MeshInstance3D] = []
	for child: Node in sign_node.get_children():
		if child is MeshInstance3D and String(child.name).begins_with("Glow") \
				and (child as MeshInstance3D).material_override is ShaderMaterial:
			glows.append(child as MeshInstance3D)
	return glows


func _apply_tube(index: int, lit: bool) -> void:
	_tube_lit[index] = lit
	var albedo := _tube_albedo[index]
	if not lit:
		albedo = Color(albedo.r * DIM_GLOW, albedo.g * DIM_GLOW, albedo.b * DIM_GLOW, albedo.a)
	_tube_materials[index].set_shader_parameter(&"albedo", albedo)
	var labels: Array = _tube_labels[index]
	var colors: Array = _tube_label_colors[index]
	for k: int in labels.size():
		var color: Color = colors[k]
		if not lit:
			color = Color(color.r * DIM_TEXT, color.g * DIM_TEXT, color.b * DIM_TEXT, color.a)
		(labels[k] as Label3D).modulate = color
	var light := _tube_lights[index]
	if light != null:
		light.light_energy = _tube_light_energy[index] * (1.0 if lit else DIM_LIGHT)


## O engasgo da janela `slot` deixa o tubo aceso em `t_usec`? Fora dele, sim. Dentro,
## de MIN_TOGGLES a MAX_TOGGLES trechos curtos alternando apagado e aceso, começando
## apagado; no quase queimado, um dos apagados pode durar até 0,8 s.
func _lit_in_slot(index: int, kind: int, slot: int, t_usec: int) -> bool:
	var seed := _tube_seed[index]
	var period: int = TUBE_PERIOD_USEC[kind]
	var start := slot * period + int(_hash01(seed, slot, 0) * TUBE_JITTER_USEC[kind])
	var into := t_usec - start
	if into < 0 or into >= MAX_TOGGLES * MAX_SEGMENT_USEC + MAX_LONG_OFF_USEC:
		return true
	var toggles := MIN_TOGGLES + mini(int(_hash01(seed, slot, 1) * (MAX_TOGGLES - MIN_TOGGLES + 1)),
			MAX_TOGGLES - MIN_TOGGLES)
	var long_off := -1
	if _hash01(seed, slot, 2) < TUBE_LONG_CHANCE[kind]:
		var offs := ceili(toggles / 2.0)
		long_off = 2 * mini(int(_hash01(seed, slot, 3) * offs), offs - 1)
	var edge := 0
	for segment: int in toggles:
		var length := MIN_SEGMENT_USEC + int(_hash01(seed, slot, 4 + segment) * (MAX_SEGMENT_USEC - MIN_SEGMENT_USEC))
		if segment == long_off:
			length = MIN_LONG_OFF_USEC + int(_hash01(seed, slot, 12) * (MAX_LONG_OFF_USEC - MIN_LONG_OFF_USEC))
		edge += length
		if into < edge:
			return segment % 2 == 1
	return true


## Sorteio puro em [0, 1) a partir de três inteiros.
static func _hash01(a: int, b: int, c: int) -> float:
	var h := ((a * 73_856_093) ^ (b * 19_349_663) ^ (c * 83_492_791)) & 0xFFFFFFFF
	h = (((h >> 16) ^ h) * 0x45d9f3b) & 0xFFFFFFFF
	h = (((h >> 16) ^ h) * 0x45d9f3b) & 0xFFFFFFFF
	h = (h >> 16) ^ h
	return float(h) / 4294967296.0


# --- anúncios --------------------------------------------------------------------------

func _build_ads() -> void:
	var own: Array[Array] = []
	for plaza: Node in _city.get_children():
		if not String(plaza.name).begins_with("Plaza"):
			continue
		var screens := plaza.get_node_or_null("Screens")
		if screens == null:
			continue
		for panel: Node in screens.get_children():
			# Só os anúncios: o LiveScreen e o RankingBoard ficam como estão.
			if not String(panel.name).begins_with("Ad"):
				continue
			var screen := panel.get_node_or_null("Screen") as MeshInstance3D
			var label := panel.get_node_or_null("Text") as Label3D
			if screen == null or label == null or not (screen.material_override is ShaderMaterial):
				continue
			var material := (screen.material_override as ShaderMaterial).duplicate() as ShaderMaterial
			screen.material_override = material
			var size := screen.get_aabb().size
			_ad_panels.append(panel as Node3D)
			_ad_labels.append(label)
			_ad_materials.append(material)
			_ad_boxes.append(Vector2(size.x * screen.scale.x, size.y * screen.scale.y) * TEXT_FIT)
			own.append([label.text, material.get_shader_parameter(&"color_top"),
					material.get_shader_parameter(&"color_bottom")])
	if own.is_empty():
		return
	# A fila: o anúncio de hoje de cada painel, espaçados, e os novos nos vãos. Os
	# painéis andam juntos pela fila e defasados no tempo, então dois painéis nunca
	# mostram o mesmo anúncio ao mesmo tempo.
	var total := own.size() + NEW_ADS.size()
	_ads.resize(total)
	var starts := PackedInt32Array()
	for i: int in own.size():
		var start := roundi(float(i) * total / own.size())
		starts.append(start)
		_ads[start] = own[i]
	var next_new := 0
	for slot: int in total:
		if _ads[slot].is_empty():
			_ads[slot] = NEW_ADS[next_new]
			next_new += 1
	var now := _now_usec()
	var every := int(ad_every * 1_000_000.0)
	for i: int in own.size():
		_ad_index.append(starts[i])
		_ad_next.append(now + every * (i + 1) / own.size())
		_ad_cut_until.append(0)


func _update_ads(now: int) -> void:
	for i: int in _ad_panels.size():
		if _ad_cut_until[i] > 0:
			if now >= _ad_cut_until[i]:
				_ad_cut_until[i] = 0
				_show_ad(i, (_ad_index[i] + 1) % _ads.size())
				_ad_next[i] = now + int(ad_every * 1_000_000.0)
		elif now >= _ad_next[i]:
			# Troca de canal: texto escondido e tela clara por um instante.
			_ad_cut_until[i] = now + _rng.randi_range(CHANNEL_MIN_USEC, CHANNEL_MAX_USEC)
			_ad_labels[i].visible = false
			_ad_materials[i].set_shader_parameter(&"color_top", CHANNEL_TOP)
			_ad_materials[i].set_shader_parameter(&"color_bottom", CHANNEL_BOTTOM)


func _show_ad(index: int, ad: int) -> void:
	_ad_index[index] = ad
	var entry: Array = _ads[ad]
	var label := _ad_labels[index]
	var text := String(entry[0])
	label.text = text
	# Cabe na caixa da tela, como o gerador mede.
	var font := label.font if label.font != null else ThemeDB.fallback_font
	var measured := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, label.font_size)
	var box := _ad_boxes[index]
	label.pixel_size = minf(box.x / maxf(measured.x, 1.0), box.y / maxf(measured.y, 1.0))
	label.visible = true
	_ad_materials[index].set_shader_parameter(&"color_top", entry[1])
	_ad_materials[index].set_shader_parameter(&"color_bottom", entry[2])


# --- vapor ------------------------------------------------------------------------------

func _build_vents() -> void:
	var grate_mesh := BoxMesh.new()
	grate_mesh.size = GRATE_SIZE
	var grate_material := _toon(METAL)
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(0.05, 0.012, GRATE_SIZE.z - 0.1)
	var bars := MultiMesh.new()
	bars.transform_format = MultiMesh.TRANSFORM_3D
	bars.mesh = bar_mesh
	bars.instance_count = GRATE_BARS
	for k: int in GRATE_BARS:
		var x := (k - (GRATE_BARS - 1) * 0.5) * (GRATE_SIZE.x - 0.16) / (GRATE_BARS - 1)
		bars.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(x, GRATE_SIZE.y * 0.5 + 0.006, 0.0)))
	var bar_material := _toon(STEEL)

	var steam_material := ShaderMaterial.new()
	steam_material.shader = STEAM_SHADER
	var steam_process := _steam_process()
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE

	for index: int in vents.size():
		var grate := MeshInstance3D.new()
		grate.name = "Vent%d" % (index + 1)
		grate.mesh = grate_mesh
		grate.material_override = grate_material
		grate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Acima da pintura da avenida (0,027 m) e das juntas da praça.
		grate.position = vents[index] + Vector3(0.0, 0.012 + GRATE_SIZE.y * 0.5, 0.0)
		add_child(grate)

		var grid := MultiMeshInstance3D.new()
		grid.name = "Bars"
		grid.multimesh = bars
		grid.material_override = bar_material
		grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grate.add_child(grid)

		var steam := GPUParticles3D.new()
		steam.name = "Steam"
		steam.amount = STEAM_AMOUNT
		steam.amount_ratio = STEAM_RATIO
		steam.lifetime = STEAM_LIFETIME
		steam.preprocess = STEAM_LIFETIME
		steam.randomness = 0.4
		steam.process_material = steam_process
		steam.draw_pass_1 = puff
		steam.material_override = steam_material
		steam.draw_order = GPUParticles3D.DRAW_ORDER_VIEW_DEPTH
		steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		steam.visibility_aabb = AABB(Vector3(-4.0, -0.5, -4.0), Vector3(8.0, 6.5, 8.0))
		steam.position = Vector3(0.0, GRATE_SIZE.y * 0.5, 0.0)
		steam.emitting = true
		grate.add_child(steam)

		_vent_nodes.append(grate)
		_steam.append(steam)
		_puff_next.append(_now_usec() + _rng.randi_range(PUFF_MIN_USEC, PUFF_MAX_USEC))
		_puff_until.append(0)


func _steam_process() -> ParticleProcessMaterial:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(GRATE_SIZE.x * 0.38, 0.01, GRATE_SIZE.z * 0.34)
	process.direction = Vector3.UP
	process.spread = 8.0
	process.initial_velocity_min = 0.7
	process.initial_velocity_max = 1.0
	# Sobe de 2,5 a 4 m em 3 a 4 s e deriva com o vento.
	process.gravity = Vector3(wind.x * 0.28, 0.06, wind.z * 0.28)
	process.lifetime_randomness = 0.25
	# Cresce de ~0,4 a ~1,6 m.
	process.scale_min = 1.45
	process.scale_max = 1.75
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.25))
	grow.add_point(Vector2(0.35, 0.68))
	grow.add_point(Vector2(1.0, 1.0))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	# Alpha: entra rápido e cai com a vida (o shader também corrói a borda).
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.1, 0.55, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	process.color_ramp = fade_texture
	return process


## Baforada mais forte de vez em quando, por PUFF_USEC.
func _update_vents(now: int) -> void:
	for index: int in _steam.size():
		if _puff_until[index] > 0:
			if now >= _puff_until[index]:
				_puff_until[index] = 0
				_steam[index].amount_ratio = STEAM_RATIO
				_steam[index].speed_scale = 1.0
				_puff_next[index] = now + _rng.randi_range(PUFF_MIN_USEC, PUFF_MAX_USEC)
		elif now >= _puff_next[index]:
			_puff_until[index] = now + PUFF_USEC
			_steam[index].amount_ratio = 1.0
			_steam[index].speed_scale = PUFF_SPEED


# --- folhetos e papel picado -------------------------------------------------------------

func _build_leaflets() -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	# 60 × 6 × 50 m, entre 0,3 e 6 m de altura.
	process.emission_box_extents = Vector3(30.0, 2.5, 25.0)
	var along := Vector3(wind.x, 0.0, wind.z)
	# A favor do vento, descendo devagar (~0,2 m/s).
	process.direction = ((along.normalized() if along.length() > 0.01 else Vector3.RIGHT)
			+ Vector3(0.0, -0.05, 0.0)).normalized()
	process.spread = 25.0
	process.flatness = 1.0
	process.initial_velocity_min = along.length() * 0.7
	process.initial_velocity_max = along.length() * 1.15
	process.gravity = Vector3(0.0, -0.01, 0.0)
	process.lifetime_randomness = 0.28
	process.scale_curve = _pop_curve()
	_leaflets = _paper_emitter("Leaflets", 0, LEAFLET_SIZE, LEAFLET_AMOUNT, LEAFLET_LIFETIME, process)
	# Caixa recuada contra o vento, metade da deriva de uma vida (~14 m): os folhetos
	# passam a vida sobre a praça em vez de saírem dela pelo lado de baixo do vento.
	_leaflets.position = _local(_center) - along * LEAFLET_LIFETIME * 0.4 + Vector3(0.0, 1.5 + 2.5, 0.0)
	_leaflets.preprocess = LEAFLET_LIFETIME
	_leaflets.visibility_aabb = AABB(Vector3(-55.0, -4.0, -50.0), Vector3(110.0, 10.0, 100.0))
	_leaflets.emitting = true
	add_child(_leaflets)


func _build_rain() -> void:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(25.0, 1.0, 20.0)
	process.direction = Vector3.DOWN
	process.spread = 12.0
	# Cai 14 m em 5 a 7 s: a gravidade e o arrasto quase se anulam.
	process.initial_velocity_min = 2.0
	process.initial_velocity_max = 2.8
	process.gravity = Vector3(wind.x * 0.15, -1.0, wind.z * 0.15)
	process.damping_min = 0.9
	process.damping_max = 1.1
	process.lifetime_randomness = 0.1
	process.scale_min = 1.0
	process.scale_max = 1.6
	process.scale_curve = _pop_curve()
	for k: int in RAIN_EMITTERS:
		var rain := _paper_emitter("Confetti%d" % (k + 1), 1, CONFETTI_SIZE, RAIN_AMOUNT, RAIN_LIFETIME, process)
		rain.one_shot = true
		rain.explosiveness = 0.6
		rain.position = _local(_center) + Vector3(0.0, RAIN_HEIGHT, 0.0)
		rain.visibility_aabb = AABB(Vector3(-36.0, -RAIN_HEIGHT - 1.5, -32.0), Vector3(72.0, RAIN_HEIGHT + 4.0, 64.0))
		rain.emitting = false
		add_child(rain)
		_rain.append(rain)


func _add_stand(stand: CrowdStand) -> void:
	if _stands.has(stand):
		return
	var process := ParticleProcessMaterial.new()
	# Três canhões ao longo do trecho, na altura do peito, logo atrás da faixa.
	var spots := Image.create_empty(3, 1, false, Image.FORMAT_RGBF)
	for k: int in 3:
		spots.set_pixel(k, 0, Color((k - 1) * stand.length / 3.0, 1.5, stand.tape_offset * 0.4))
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	process.emission_point_texture = ImageTexture.create_from_image(spots)
	process.emission_point_count = 3
	# Para cima e para a praça (+Z local do trecho).
	process.direction = Vector3(0.0, 0.9, 0.44)
	process.spread = 14.0
	process.initial_velocity_min = 8.0
	process.initial_velocity_max = 11.0
	process.gravity = Vector3(wind.x * 0.3, -3.0, wind.z * 0.3)
	process.damping_min = 2.2
	process.damping_max = 2.8
	process.lifetime_randomness = 0.3
	process.scale_min = 1.0
	process.scale_max = 1.6
	process.scale_curve = _pop_curve()
	var pool: Array[GPUParticles3D] = []
	for k: int in CANNONS_PER_STAND:
		var cannon := _paper_emitter("Cannon%d" % (_stands.size() * CANNONS_PER_STAND + k + 1), 1, CONFETTI_SIZE,
				CANNON_AMOUNT, CANNON_LIFETIME, process)
		cannon.one_shot = true
		cannon.explosiveness = 0.9
		cannon.transform = global_transform.affine_inverse() * stand.global_transform
		cannon.visibility_aabb = AABB(Vector3(-stand.length * 0.5 - 8.0, -2.0, -6.0),
				Vector3(stand.length + 16.0, 14.0, 20.0))
		cannon.emitting = false
		add_child(cannon)
		pool.append(cannon)
	_stands[stand] = pool
	stand.roared.connect(_on_roared.bind(stand))
	stand.tree_exiting.connect(_on_stand_exiting.bind(stand))


func _on_stand_exiting(stand: CrowdStand) -> void:
	for cannon: GPUParticles3D in _stands.get(stand, []):
		_fired_at.erase(cannon)
		_airborne.erase(cannon)
		cannon.queue_free()
	_stands.erase(stand)


func _paper_emitter(node_name: String, kind: int, size: Vector2, amount: int, lifetime: float,
		process: ParticleProcessMaterial) -> GPUParticles3D:
	var quad := QuadMesh.new()
	quad.size = size
	var material := ShaderMaterial.new()
	material.shader = PAPER_SHADER
	material.set_shader_parameter(&"kind", kind)
	material.set_shader_parameter(&"lifetime", lifetime)
	var emitter := GPUParticles3D.new()
	emitter.name = node_name
	emitter.amount = amount
	emitter.lifetime = lifetime
	emitter.randomness = 0.3
	emitter.process_material = process
	emitter.draw_pass_1 = quad
	emitter.material_override = material
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return emitter


## Nasce e some encolhendo, sem estalo.
func _pop_curve() -> CurveTexture:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.04, 1.0))
	curve.add_point(Vector2(0.92, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture


func _on_node_added(node: Node) -> void:
	if node is CrowdStand:
		_add_stand(node as CrowdStand)
	elif node is StyleRank and not is_instance_valid(_style):
		_style = node as StyleRank


## Público e nota de estilo que já estavam na cena antes deste nó.
func _scan_scene() -> void:
	var root := get_tree().root
	for node: Node in root.find_children("*", "CrowdStand", true, false):
		_add_stand(node as CrowdStand)
	if not is_instance_valid(_style):
		var found := root.find_children("*", "StyleRank", true, false)
		if not found.is_empty():
			_style = found[0] as StyleRank


## Um trecho do público gritou (a nota chegou a S): o canhão dele dispara e chove
## papel picado, uma vez só por subida (são três trechos no mesmo quadro). Grito
## pouco depois da última comemoração (nota oscilando em volta de S): nada.
func _on_roared(stand: CrowdStand) -> void:
	var now := _now_usec()
	if now - _roar_at >= ROAR_DEDUP_USEC:
		_roar_at = now
		_roar_live = now - _last_celebration >= CELEBRATE_COOLDOWN_USEC
		if _roar_live:
			var rank := cheer_rank
			if is_instance_valid(_style):
				rank = maxi(rank, _style.rank())
			_peak = maxi(_peak, rank)
			_last_celebration = now
			_celebrate(rank, false)
	if _roar_live:
		_fire(_stands.get(stand, []), 1.0)


## Notas acima de S: cada subida acima do pico dispara outra rajada, maior. O pico só
## zera com a nota abaixo de S e a última comemoração já longe.
func _poll_rank() -> void:
	if not is_instance_valid(_style):
		_style = null
		return
	var rank := _style.rank()
	var now := _now_usec()
	if rank < cheer_rank:
		if now - _last_celebration >= CELEBRATE_COOLDOWN_USEC:
			_peak = rank
		return
	if rank > cheer_rank and rank > _peak:
		_last_celebration = now
		_celebrate(rank, true)
	_peak = maxi(_peak, rank)


## Chuva sobre a praça; nas notas acima de S, os canhões de todos os trechos vão
## junto (no grito, cada trecho dispara o seu em `_on_roared`).
func _celebrate(rank: int, all_cannons: bool) -> void:
	var ratio := clampf(RAIN_RATIO_BASE + RAIN_RATIO_STEP * (rank - cheer_rank), RAIN_RATIO_BASE, 1.0)
	if _fire(_rain, ratio):
		_last_rain = _now_usec()
		bursts += 1
	if all_cannons:
		for stand: CrowdStand in _stands:
			_fire(_stands[stand], 1.0)


## Dispara o emissor livre do rodízio usado há mais tempo, sem cortar o papel de uma
## rajada anterior: um emissor `one_shot` ainda tem papel no ar até o `finished`
## (vida × (2 − explosiveness), em tempo de jogo). Todos ocupados: ignora a rajada.
func _fire(pool: Array, ratio: float) -> bool:
	var pick: GPUParticles3D = null
	var oldest := 0
	for emitter: GPUParticles3D in pool:
		if _airborne.has(emitter):
			continue
		var fired: int = _fired_at.get(emitter, -1)
		if pick == null or fired < oldest:
			pick = emitter
			oldest = fired
	if pick == null:
		return false
	if not pick.finished.is_connected(_on_emitter_finished):
		pick.finished.connect(_on_emitter_finished.bind(pick))
	pick.amount_ratio = ratio
	pick.restart()
	_fired_at[pick] = _now_usec()
	_airborne[pick] = true
	return true


func _on_emitter_finished(emitter: GPUParticles3D) -> void:
	_airborne.erase(emitter)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED:
			_paused_at = Time.get_ticks_usec()
		NOTIFICATION_UNPAUSED:
			_paused_usec += Time.get_ticks_usec() - _paused_at


## Relógio real sem as pausas: o neon, os anúncios e os bueiros seguem de onde
## pararam, em vez de trocarem todos juntos ao despausar.
func _now_usec() -> int:
	return Time.get_ticks_usec() - _paused_usec


# --- utilitários ---------------------------------------------------------------------------

func _toon(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TOON
	material.set_shader_parameter(&"albedo", color)
	material.set_shader_parameter(&"scenery", true)
	return material


func _local(point: Vector3) -> Vector3:
	return to_local(point) if is_inside_tree() else point


func _shuffle(items: Array, picker: RandomNumberGenerator) -> void:
	for i: int in range(items.size() - 1, 0, -1):
		var j := picker.randi_range(0, i)
		var swap: Variant = items[i]
		items[i] = items[j]
		items[j] = swap


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
