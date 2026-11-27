extends SceneTree

# Gera scenes/world/hero_city.tscn (tarefas 011 e 014): a metrópole noturna em
# volta da Praça do Índice. A praça (60 × 60 m) e os blocos de jogo continuam em
# scenes/main.tscn; aqui ficam os quarteirões (com colisão), ruas, becos,
# telhados, passarelas, letreiros, telões e mobiliário.
# Uso: godot_console --headless --path . -s tools/build_hero_city.gd

const OUT: String = "res://scenes/world/hero_city.tscn"
const PLAZA: float = 30.0
const BLOCK_END: float = 62.0
const CITY: float = 70.0
const SLOT: float = 6.0

const PLAZA_LINE := Color(0.16, 0.18, 0.25)
const ASPHALT := Color(0.09, 0.10, 0.14)
const SIDEWALK := Color(0.34, 0.36, 0.44)
const CURB := Color(0.20, 0.21, 0.27)
const PAINT_WHITE := Color(0.92, 0.93, 0.95)
const PAINT_YELLOW := Color(0.98, 0.78, 0.12)
const METAL := Color(0.13, 0.14, 0.19)
const STEEL := Color(0.30, 0.33, 0.40)
const GLASS := Color(0.62, 0.88, 0.98)
const WARM_LIGHT := Color(1.0, 0.90, 0.58)
const KONBINI_LIGHT := Color(0.93, 0.98, 1.0)
const LANTERN := Color(1.0, 0.30, 0.16)
const INDEX_BLUE := Color(0.10, 0.52, 0.95)

const ACCENTS: Array[Color] = [
	Color(0.95, 0.20, 0.30), Color(0.10, 0.78, 0.92), Color(0.99, 0.70, 0.12),
	Color(0.62, 0.34, 0.98), Color(0.16, 0.86, 0.52), Color(0.98, 0.32, 0.70),
]
const BUILDING_COLORS: Array[Color] = [
	Color(0.21, 0.23, 0.33), Color(0.27, 0.23, 0.27), Color(0.17, 0.21, 0.27),
	Color(0.29, 0.27, 0.31), Color(0.19, 0.19, 0.31), Color(0.23, 0.27, 0.31),
]
const SHOPS: Array[String] = [
	"CAFÉ PEDESTAL", "FIGURINHAS & CIA", "AUTÓGRAFOS 24H", "LOJA OFICIAL DO ÍNDICE",
	"BARBEARIA TOP 10", "CAPAS & BOTAS", "LANCHES DO AJUDANTE", "ACADEMIA PÓS-CRÉDITOS",
	"BANCA DO RANKING", "ÓTICA VISÃO ALÉM", "FÃ-CLUBE CENTRAL", "SEGUROS COLATERAL",
	"TV ÍNDICE • ESTÚDIO 2", "ALFAIATE DE UNIFORMES", "FLIPERAMA NÍVEL 99", "KARAOKÊ BIS",
]
const POSTERS: Array[String] = [
	"CONFIE.", "QUEM É O\nNº 1?", "VOTE NO SEU\nHERÓI", "CONFIANÇA\nÉ PODER",
	"SUBIU 3\nPOSIÇÕES!", "NÃO VAIE.\nAPLAUDA.", "PROCURA-SE:\nPAPARAZZO", "HOJE:\nTOP 10",
]
# Palavras genéricas (não são marcas): lámen, karaokê, bar, farmácia, livros,
# café, hotel, macarrão, sushi, saquê, flores, herói, confiança, ranking,
# 1º lugar, jogos; em coreano: karaokê, lanchonete, farmácia, herói.
const NEON_WORDS: Array[String] = [
	"ラーメン", "カラオケ", "居酒屋", "薬", "本", "喫茶", "ホテル", "麺", "寿司", "酒", "花",
	"英雄", "信頼", "順位", "一位", "ゲーム", "노래방", "분식", "약국", "영웅",
]
const BAR_WORDS: Array[String] = ["居酒屋", "ラーメン", "焼き鳥", "寿司", "酒", "麺"]
# [nome, emblema, cor de cima, cor de baixo]
const HEROES: Array[Array] = [
	["VÉRTICE", "triangle", Color(0.15, 0.85, 0.95), Color(0.05, 0.25, 0.55)],
	["DAMA ÍON", "diamond", Color(0.72, 0.45, 1.0), Color(0.22, 0.08, 0.45)],
	["COLOSSO", "block", Color(1.0, 0.62, 0.18), Color(0.55, 0.16, 0.05)],
	["FAROL", "disc", Color(1.0, 0.90, 0.30), Color(0.60, 0.36, 0.05)],
	["TROVOADA", "bolt", Color(0.45, 0.62, 1.0), Color(0.08, 0.10, 0.38)],
	["SENHORITA ZERO", "ring", Color(1.0, 0.50, 0.72), Color(0.45, 0.06, 0.28)],
]
# Quarteirões: [x0, x1, z0, z1]. O que sobra entre eles é rua, avenida ou beco.
const BLOCKS: Array[Array] = [
	[-62, -19, -62, -30], [19, 62, -62, -30],
	[-62, -30, -30, -12], [-62, -30, -9, 13], [30, 62, -30, 13],
	[-62, -30, 26, 62], [-30, -5, 30, 62], [20, 30, 48, 62], [30, 62, 26, 62],
]
# Lotes fixos: [x0, x1, z0, z1, altura]. Os baixos têm telhado andável.
const FIXED_LOTS: Array[Array] = [
	[-16, -5, -46, -30, 6], [-16, -5, -62, -46, 11], [5, 19, -62, -30, 6],
	[5, 17, 30, 62, 7], [20, 30, 30, 48, 7],
]
# Becos: [x0, x1, z0, z1].
const ALLEYS: Array[Array] = [[-19, -16, -62, -30], [-62, -30, -12, -9], [17, 20, 30, 62]]

var _rng := RandomNumberGenerator.new()
var _pickup_script: Script = load("res://scripts/world/pickup_prop.gd")
var _pickups: int = 0
var _toon: Shader = load("res://shaders/toon.gdshader")
var _building_shader: Shader = load("res://shaders/building.gdshader")
var _screen_shader: Shader = load("res://shaders/screen.gdshader")
var _font: Font = ThemeDB.fallback_font
var _box := BoxMesh.new()
var _quad := QuadMesh.new()
var _cylinder := CylinderMesh.new()
var _prism := PrismMesh.new()
var _sphere := SphereMesh.new()
var _torus := TorusMesh.new()
var _materials: Dictionary = {}
var _lots: Array[Array] = []
var _shop_index: int = 0
var _poster_index: int = 0
var _hero_index: int = 0
var _word_index: int = 0
var _street_slots: int = 0
var _lights: int = 0


func _initialize() -> void:
	_rng.seed = 20261127
	_cylinder.radial_segments = 24
	_cylinder.rings = 1
	_sphere.radial_segments = 24
	_sphere.rings = 12
	_torus.inner_radius = 0.72
	_torus.outer_radius = 1.0

	var root := Node3D.new()
	root.name = "HeroCity"
	_plan_lots()
	_build_ground(_group(root, "Ground"))
	_build_blocks(_group(root, "Blocks"))
	_build_rooftop_routes(_group(root, "RooftopRoutes"))
	var sides: Array[Node3D] = [
		_group(root, "PlazaNorth", Vector3(0, 0, -PLAZA), 0.0),
		_group(root, "PlazaSouth", Vector3(0, 0, PLAZA), PI),
		_group(root, "PlazaWest", Vector3(-PLAZA, 0, 0), PI * 0.5),
		_group(root, "PlazaEast", Vector3(PLAZA, 0, 0), -PI * 0.5),
	]
	for index: int in sides.size():
		_build_screens(_group(sides[index], "Screens"), index)
		_build_props(_group(sides[index], "Props"), index)
	_build_outskirts(_group(root, "Outskirts"))
	_build_overhead(_group(root, "Overhead"))
	_build_podium(_group(root, "Podium"))
	_build_stage(_group(root, "Stage"))
	_build_corridor(_group(root, "Scaffolds"))

	_own(root, root)
	var scene := PackedScene.new()
	var error := scene.pack(root)
	if error == OK:
		error = ResourceSaver.save(scene, OUT)
	if error != OK:
		push_error("Falha ao gravar %s (%d)" % [OUT, error])
	else:
		print("OK | %s gravada (%d lotes, %d luzes)" % [OUT, _lots.size(), _lights])
	root.free()
	quit(0 if error == OK else 1)


# --- utilitários -------------------------------------------------------------

func _own(node: Node, root: Node) -> void:
	for child: Node in node.get_children():
		child.owner = root
		_own(child, root)


# Objeto que o herói pega e transmuta (tecla G), posto ao lado do mobiliário.
# `kind`: 0 lata, 1 saco de lixo, 2 placa (PickupProp.Kind).
func _pickup(parent: Node, kind: int, at: Vector3, rot_y: float = 0.0) -> void:
	var prop := _group(parent, "Pickup", at + Vector3.UP * 0.03, rot_y)
	prop.set_script(_pickup_script)
	prop.set(&"kind", kind)
	_pickups += 1


func _group(parent: Node, group_name: String, at := Vector3.ZERO, rot_y: float = 0.0) -> Node3D:
	var node := Node3D.new()
	node.name = group_name
	node.position = at
	node.rotation.y = rot_y
	parent.add_child(node, true)
	return node


func _paint(color: Color, unlit: bool = false) -> ShaderMaterial:
	var key := "toon:%s:%s" % [color.to_html(), unlit]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = _toon
		material.set_shader_parameter(&"albedo", color)
		material.set_shader_parameter(&"scenery", true)
		if unlit:
			material.set_shader_parameter(&"unlit", true)
		_materials[key] = material
	return _materials[key]


func _screen_material(top: Color, bottom: Color) -> ShaderMaterial:
	var key := "screen:%s:%s" % [top.to_html(), bottom.to_html()]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = _screen_shader
		material.set_shader_parameter(&"color_top", top)
		material.set_shader_parameter(&"color_bottom", bottom)
		_materials[key] = material
	return _materials[key]


func _building_material(color: Color, lit_ratio: float, cell: Vector2, base: float = 6.8) -> ShaderMaterial:
	var key := "building:%s:%.2f:%s:%.1f" % [color.to_html(), lit_ratio, cell, base]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = _building_shader
		material.set_shader_parameter(&"albedo", color)
		material.set_shader_parameter(&"glass_color", color.darkened(0.6).lerp(Color(0.05, 0.08, 0.2), 0.4))
		material.set_shader_parameter(&"lit_ratio", lit_ratio)
		material.set_shader_parameter(&"window_cell", cell)
		material.set_shader_parameter(&"base_height", base)
		_materials[key] = material
	return _materials[key]


func _mesh(parent: Node, mesh: Mesh, node_name: String, at: Vector3, size: Vector3,
		material: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.position = at
	node.rotation = rot
	node.scale = size
	node.material_override = material
	parent.add_child(node, true)
	return node


func _solid(parent: Node, node_name: String, at: Vector3, size: Vector3, rot := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	body.name = node_name + "Body"
	body.position = at
	body.rotation = rot
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider, true)
	parent.add_child(body, true)


func _block(parent: Node, node_name: String, at: Vector3, size: Vector3, color: Color,
		solid: bool = false, rot := Vector3.ZERO, unlit: bool = false) -> MeshInstance3D:
	var node := _mesh(parent, _box, node_name, at, size, _paint(color, unlit), rot)
	if solid:
		_solid(parent, node_name, at, size, rot)
	return node


func _panel(parent: Node, node_name: String, at: Vector3, size: Vector2, top: Color, bottom: Color,
		rot := Vector3.ZERO) -> MeshInstance3D:
	return _mesh(parent, _quad, node_name, at, Vector3(size.x, size.y, 1.0), _screen_material(top, bottom), rot)


# Texto que cabe numa caixa (largura × altura, em metros).
func _text(parent: Node, text: String, at: Vector3, fit: Vector2, color: Color,
		rot := Vector3.ZERO) -> Label3D:
	var label := Label3D.new()
	label.name = "Text"
	label.text = text
	label.font_size = 96
	label.outline_size = 0
	label.shaded = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.modulate = color
	label.line_spacing = -14.0
	var size := _font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 96)
	label.pixel_size = minf(fit.x / maxf(size.x, 1.0), fit.y / maxf(size.y, 1.0))
	label.position = at
	label.rotation = rot
	parent.add_child(label, true)
	return label


func _vertical(word: String) -> String:
	var letters: PackedStringArray = []
	for index: int in word.length():
		letters.append(word[index])
	return "\n".join(letters)


func _next_word() -> String:
	_word_index += 1
	return NEON_WORDS[(_word_index * 7) % NEON_WORDS.size()]


func _light(parent: Node, at: Vector3, color: Color, reach: float = 9.0, energy: float = 1.3) -> void:
	if _lights >= 26:
		return
	_lights += 1
	var lamp := OmniLight3D.new()
	lamp.name = "NeonLight"
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.shadow_enabled = false
	parent.add_child(lamp, true)


# --- planta da cidade ---------------------------------------------------------------

func _plan_lots() -> void:
	for lot: Array in FIXED_LOTS:
		_lots.append([float(lot[0]), float(lot[1]), float(lot[2]), float(lot[3]), float(lot[4])])
	for block: Array in BLOCKS:
		var x0: float = block[0]
		var x1: float = block[1]
		var z0: float = block[2]
		var z1: float = block[3]
		# Quem encosta na praça precisa de altura para os telões.
		var by_plaza := x0 <= PLAZA and x1 >= -PLAZA and z0 <= PLAZA and z1 >= -PLAZA
		var along_x := (x1 - x0) >= (z1 - z0)
		var start := x0 if along_x else z0
		var finish := x1 if along_x else z1
		while start < finish - 0.01:
			var width := _rng.randf_range(10.0, 16.0)
			if finish - start - width < 7.0:
				width = finish - start
			var height := _rng.randf_range(24.0, 46.0) if by_plaza else _rng.randf_range(12.0, 40.0)
			if along_x:
				_lots.append([start, start + width, z0, z1, height])
			else:
				_lots.append([x0, x1, start, start + width, height])
			start += width


func _in_any_lot(point: Vector3) -> bool:
	for lot: Array in _lots:
		if point.x > lot[0] and point.x < lot[1] and point.z > lot[2] and point.z < lot[3]:
			return true
	return false


func _street_kind(point: Vector3) -> String:
	if absf(point.x) < PLAZA and absf(point.z) < PLAZA:
		return "plaza"
	for alley: Array in ALLEYS:
		if point.x > alley[0] - 0.5 and point.x < alley[1] + 0.5 and point.z > alley[2] - 0.5 and point.z < alley[3] + 0.5:
			return "alley"
	return "street"


# --- chão ---------------------------------------------------------------------

func _build_ground(ground: Node3D) -> void:
	# Chão fora da praça (a praça é o Floor de main.tscn): quatro lajes com colisão.
	var span := CITY - PLAZA
	_block(ground, "GroundNorth", Vector3(0, -0.5, -(PLAZA + span * 0.5)), Vector3(CITY * 2.0, 1.0, span), ASPHALT, true)
	_block(ground, "GroundSouth", Vector3(0, -0.5, PLAZA + span * 0.5), Vector3(CITY * 2.0, 1.0, span), ASPHALT, true)
	_block(ground, "GroundWest", Vector3(-(PLAZA + span * 0.5), -0.5, 0), Vector3(span, 1.0, PLAZA * 2.0), ASPHALT, true)
	_block(ground, "GroundEast", Vector3(PLAZA + span * 0.5, -0.5, 0), Vector3(span, 1.0, PLAZA * 2.0), ASPHALT, true)

	# Calçada da praça, interrompida nas bocas das avenidas.
	for sign: float in [-1.0, 1.0]:
		for part: float in [-1.0, 1.0]:
			_block(ground, "Sidewalk", Vector3(part * 17.4, 0.012, sign * 28.4), Vector3(24.8, 0.02, 3.2), SIDEWALK)
		_block(ground, "Sidewalk", Vector3(sign * 28.4, 0.012, -8.65), Vector3(3.2, 0.02, 42.7), SIDEWALK)
		_block(ground, "Sidewalk", Vector3(sign * 28.4, 0.012, 28.25), Vector3(3.2, 0.02, 3.5), SIDEWALK)
	# Juntas do piso da praça.
	for index: int in 14:
		_block(ground, "Joint", Vector3(-26.0 + index * 4.0, 0.008, -7.0), Vector3(0.07, 0.012, 38.8), PLAZA_LINE)
	for index: int in 10:
		_block(ground, "Joint", Vector3(0, 0.008, -26.0 + index * 4.0), Vector3(52.8, 0.012, 0.07), PLAZA_LINE)

	# Avenida leste-oeste: atravessa a praça (corredor em z = 20) e a cidade.
	_block(ground, "Avenue", Vector3(0, 0.01, 19.5), Vector3(PLAZA * 2.0, 0.016, 13.0), ASPHALT)
	for z: float in [13.2, 25.8]:
		_block(ground, "AvenueEdge", Vector3(0, 0.022, z), Vector3(CITY * 2.0, 0.01, 0.16), PAINT_WHITE)
	for index: int in 34:
		var x := -66.0 + index * 4.0
		_block(ground, "LaneDash", Vector3(x, 0.022, 17.6), Vector3(2.4, 0.01, 0.18), PAINT_YELLOW)
		_block(ground, "LaneDash", Vector3(x, 0.022, 22.4), Vector3(2.4, 0.01, 0.18), PAINT_YELLOW)
	for side: float in [-1.0, 1.0]:
		for index: int in 12:
			_block(ground, "Crosswalk", Vector3(side * 27.6, 0.022, 14.0 + index), Vector3(3.2, 0.01, 0.5), PAINT_WHITE)
		# Avenidas norte e sul.
		for index: int in 8:
			_block(ground, "LaneDash", Vector3(0, 0.022, side * (33.0 + index * 4.0)), Vector3(0.18, 0.01, 2.4), PAINT_YELLOW)
		for index: int in 9:
			_block(ground, "Crosswalk", Vector3(-4.0 + index, 0.022, side * 32.0), Vector3(0.5, 0.01, 3.0), PAINT_WHITE)
		# Anel externo.
		for index: int in 17:
			var along := -64.0 + index * 8.0
			_block(ground, "RingDash", Vector3(along, 0.022, side * 66.0), Vector3(3.0, 0.01, 0.18), PAINT_YELLOW)
			_block(ground, "RingDash", Vector3(side * 66.0, 0.022, along), Vector3(0.18, 0.01, 3.0), PAINT_YELLOW)
	_text(ground, "ZONA DE HERÓIS", Vector3(-9.0, 0.03, 15.3), Vector2(9.0, 1.3), PAINT_YELLOW, Vector3(-PI * 0.5, 0, 0))
	_text(ground, "DEVAGAR • FÃS NA PISTA", Vector3(9.0, 0.03, 24.4), Vector2(11.0, 1.1), PAINT_WHITE, Vector3(-PI * 0.5, 0, 0))
	_text(ground, "止まれ", Vector3(0.0, 0.03, -36.5), Vector2(4.0, 1.6), PAINT_WHITE, Vector3(-PI * 0.5, 0, 0))
	_text(ground, "止まれ", Vector3(0.0, 0.03, 36.5), Vector2(4.0, 1.6), PAINT_WHITE, Vector3(-PI * 0.5, PI, 0))

	# Emblema do Índice pintado no ponto de partida do herói: anel + três barras.
	var emblem := _group(ground, "IndexEmblem", Vector3(0, 0, 7.0))
	_mesh(emblem, _cylinder, "Ring", Vector3(0, 0.014, 0), Vector3(3.7, 0.004, 3.7), _paint(INDEX_BLUE, true))
	_mesh(emblem, _cylinder, "Core", Vector3(0, 0.02, 0), Vector3(3.3, 0.004, 3.3), _paint(Color(0.10, 0.12, 0.19)))
	var lengths: Array[float] = [1.1, 1.9, 2.8]
	for index: int in 3:
		var length := lengths[index]
		_block(emblem, "Bar", Vector3(-1.15 + index * 1.15, 0.03, 1.2 - length * 0.5),
				Vector3(0.8, 0.008, length), PAINT_WHITE if index < 2 else PAINT_YELLOW, false, Vector3.ZERO, true)
	_text(emblem, "ÍNDICE", Vector3(0, 0.035, 2.15), Vector2(3.4, 0.8), PAINT_WHITE, Vector3(-PI * 0.5, 0, 0))


# --- quarteirões --------------------------------------------------------------------

func _build_blocks(blocks: Node3D) -> void:
	for lot: Array in _lots:
		var x0: float = lot[0]
		var x1: float = lot[1]
		var z0: float = lot[2]
		var z1: float = lot[3]
		var height: float = lot[4]
		var center := Vector3((x0 + x1) * 0.5, height * 0.5, (z0 + z1) * 0.5)
		var size := Vector3(x1 - x0, height, z1 - z0)
		var color := BUILDING_COLORS[_rng.randi() % BUILDING_COLORS.size()]
		var building := _group(blocks, "Lot")
		_mesh(building, _box, "Building", center, size,
				_building_material(color, 0.26 + 0.08 * (_rng.randi() % 4), Vector2(2.4, 3.2), minf(6.8, height)))
		_solid(building, "Building", center, size)
		_build_roof(building, lot, color)
		var faces: Array[Array] = [
			[Vector3(center.x, 0, z1), 0.0, size.x],
			[Vector3(center.x, 0, z0), PI, size.x],
			[Vector3(x1, 0, center.z), PI * 0.5, size.z],
			[Vector3(x0, 0, center.z), -PI * 0.5, size.z],
		]
		for face: Array in faces:
			_build_face(building, face[0], face[1], face[2], height)


func _build_roof(building: Node3D, lot: Array, color: Color) -> void:
	var height: float = lot[4]
	var center := Vector3((lot[0] + lot[1]) * 0.5, height, (lot[2] + lot[3]) * 0.5)
	var size := Vector2(lot[1] - lot[0], lot[3] - lot[2])
	# Mureta do telhado.
	_block(building, "Parapet", center + Vector3(0, 0.02, 0), Vector3(size.x + 0.3, 0.3, size.y + 0.3), color.darkened(0.35))
	if height < 9.0:
		# Telhado andável: caixas de ar, caixa d'água e um outdoor pequeno, tudo sólido.
		_block(building, "RoofUnit", center + Vector3(size.x * 0.25, 0.75, size.y * 0.3), Vector3(2.2, 1.2, 1.6), STEEL, true)
		_block(building, "RoofUnit", center + Vector3(-size.x * 0.25, 0.65, -size.y * 0.3), Vector3(1.6, 1.0, 1.6), STEEL, true)
		_mesh(building, _cylinder, "WaterTank", center + Vector3(-size.x * 0.28, 1.5, size.y * 0.32),
				Vector3(1.3, 2.2, 1.3), _paint(Color(0.36, 0.30, 0.26)))
		return
	match _rng.randi() % 4:
		0:
			_mesh(building, _cylinder, "WaterTank", center + Vector3(size.x * 0.2, 1.6, 0), Vector3(1.6, 2.6, 1.6), _paint(Color(0.30, 0.26, 0.24)))
		1:
			_block(building, "Antenna", center + Vector3(size.x * 0.2, 3.5, size.y * 0.2), Vector3(0.14, 7.0, 0.14), METAL)
			_block(building, "Beacon", center + Vector3(size.x * 0.2, 7.2, size.y * 0.2), Vector3(0.3, 0.3, 0.3), Color(1.0, 0.15, 0.2), false, Vector3.ZERO, true)
		2:
			_block(building, "RoofHouse", center + Vector3(0, 1.3, 0), Vector3(size.x * 0.4, 2.6, size.y * 0.4), color.darkened(0.25))
		3:
			# Outdoor de telhado virado para a praça ou para a rua mais próxima.
			var accent := ACCENTS[_rng.randi() % ACCENTS.size()]
			var turn := atan2(-center.x, -center.z)
			var board := _group(building, "RoofBoard", center + Vector3(0, 3.0, 0), turn)
			_block(board, "Frame", Vector3(0, 0, -0.12), Vector3(7.4, 3.8, 0.2), METAL)
			_panel(board, "Screen", Vector3(0, 0, 0.02), Vector2(7.0, 3.4), accent, accent.darkened(0.6))
			_text(board, _next_word(), Vector3(0, 0, 0.06), Vector2(6.0, 2.4), PAINT_WHITE)
			for sign: float in [-1.0, 1.0]:
				_block(board, "Leg", Vector3(sign * 2.6, -2.4, -0.12), Vector3(0.2, 1.4, 0.2), METAL)


# Uma face do prédio dividida em vãos de ~6 m. Eixos locais do vão: +X ao longo
# da parede, +Z para a rua, +Y para cima.
func _build_face(building: Node3D, origin: Vector3, rot_y: float, length: float, height: float) -> void:
	var frame := _group(building, "Face", origin, rot_y)
	var count := maxi(1, roundi(length / SLOT))
	var width := length / count
	var built := 0
	for index: int in count:
		var local_x := -length * 0.5 + width * (index + 0.5)
		var probe: Vector3 = frame.transform * Vector3(local_x, 0, 1.0)
		if _in_any_lot(probe) or absf(probe.x) > CITY or absf(probe.z) > CITY:
			continue
		var kind := _street_kind(probe)
		var slot := _group(frame, "Slot", Vector3(local_x, 0, 0))
		built += 1
		match kind:
			"plaza":
				if width < 5.0:
					_build_back(slot, width)
				elif (index + _shop_index) % 4 == 2:
					_build_posters(slot)
				else:
					_build_shop(slot)
			"street":
				_street_slots += 1
				_block(slot, "Sidewalk", Vector3(0, 0.014, 0.75), Vector3(width, 0.025, 1.5), SIDEWALK)
				var roll := _rng.randf()
				if width >= 5.0 and roll < 0.14:
					_build_konbini(slot)
				elif width >= 5.0 and roll < 0.44:
					_build_bar(slot)
				elif width >= 5.0 and roll < 0.72:
					_build_shop(slot)
				else:
					_build_back(slot, width)
				if _street_slots % 3 == 0:
					_build_pole(slot, width)
				elif _street_slots % 7 == 0:
					_build_vending(slot, Vector3(width * 0.3, 0, 0.5))
			"alley":
				_build_back(slot, width)
				# Varal de lanternas atravessando o beco (só de um dos lados).
				if is_zero_approx(rot_y) or is_equal_approx(rot_y, PI * 0.5):
					_build_lantern_line(slot)
		if height >= 12.0 and kind != "alley" and _rng.randf() < 0.7:
			_build_blade_sign(slot, width, height, kind == "plaza")
		elif kind == "alley" and height >= 9.0 and _rng.randf() < 0.45:
			_build_small_sign(slot)
	if built == 0:
		building.remove_child(frame)
		frame.free()


func _build_shop(slot: Node3D) -> void:
	var accent := ACCENTS[_shop_index % ACCENTS.size()]
	var title := SHOPS[_shop_index % SHOPS.size()]
	_shop_index += 1
	_block(slot, "Sign", Vector3(0, 4.45, 0.08), Vector3(5.0, 0.95, 0.16), accent, false, Vector3.ZERO, true)
	_text(slot, title, Vector3(0, 4.45, 0.17), Vector2(4.6, 0.62), PAINT_WHITE)
	_block(slot, "Window", Vector3(-0.85, 1.65, 0.04), Vector3(3.1, 2.1, 0.08), GLASS, false, Vector3.ZERO, true)
	_block(slot, "WindowFrame", Vector3(-0.85, 0.5, 0.07), Vector3(3.3, 0.22, 0.14), METAL)
	_block(slot, "Door", Vector3(1.75, 1.2, 0.04), Vector3(1.15, 2.4, 0.08), METAL)
	_block(slot, "DoorGlass", Vector3(1.75, 1.6, 0.085), Vector3(0.75, 1.2, 0.02), GLASS.darkened(0.2), false, Vector3.ZERO, true)
	for index: int in 3:
		var figure := ACCENTS[(_shop_index + index * 2) % ACCENTS.size()]
		_block(slot, "Figure", Vector3(-1.85 + index, 1.05, 0.09), Vector3(0.34, 0.72, 0.02), figure.darkened(0.25))
	_block(slot, "Awning", Vector3(0, 3.42, 0.6), Vector3(5.0, 0.08, 1.25), accent.darkened(0.3), false, Vector3(0.36, 0, 0))
	_block(slot, "AwningEdge", Vector3(0, 3.1, 1.2), Vector3(5.0, 0.26, 0.05), PAINT_WHITE)


func _build_posters(slot: Node3D) -> void:
	_shop_index += 1
	for index: int in 3:
		var accent := ACCENTS[(_poster_index + 1) % ACCENTS.size()]
		var x := -1.8 + index * 1.8
		_block(slot, "PosterFrame", Vector3(x, 2.6, 0.03), Vector3(1.62, 2.72, 0.06), METAL)
		_panel(slot, "Poster", Vector3(x, 2.6, 0.07), Vector2(1.5, 2.6), accent, accent.darkened(0.55))
		_text(slot, POSTERS[_poster_index % POSTERS.size()], Vector3(x, 2.75, 0.09), Vector2(1.3, 1.5), PAINT_WHITE)
		_block(slot, "PosterBand", Vector3(x, 1.52, 0.08), Vector3(1.5, 0.3, 0.02), PAINT_YELLOW, false, Vector3.ZERO, true)
		_poster_index += 1


# Loja de conveniência: vitrine toda acesa e faixa de duas cores.
func _build_konbini(slot: Node3D) -> void:
	_block(slot, "Glass", Vector3(0, 1.55, 0.04), Vector3(5.2, 2.7, 0.08), KONBINI_LIGHT, false, Vector3.ZERO, true)
	for index: int in 4:
		_block(slot, "Mullion", Vector3(-2.6 + index * 1.73, 1.55, 0.09), Vector3(0.08, 2.7, 0.04), METAL)
	for shelf: int in 3:
		_block(slot, "Shelf", Vector3(-0.9, 0.7 + shelf * 0.6, 0.09), Vector3(3.0, 0.3, 0.02), ACCENTS[(shelf * 2 + 1) % ACCENTS.size()].darkened(0.2))
	_block(slot, "Band", Vector3(0, 3.35, 0.1), Vector3(5.4, 0.9, 0.2), PAINT_WHITE, false, Vector3.ZERO, true)
	_block(slot, "BandTop", Vector3(0, 3.66, 0.21), Vector3(5.4, 0.2, 0.02), Color(0.95, 0.2, 0.6), false, Vector3.ZERO, true)
	_block(slot, "BandBottom", Vector3(0, 3.04, 0.21), Vector3(5.4, 0.2, 0.02), Color(0.99, 0.75, 0.1), false, Vector3.ZERO, true)
	_text(slot, "MERCADINHO 25H  コンビニ", Vector3(0, 3.35, 0.22), Vector2(4.8, 0.36), METAL)
	_light(slot, Vector3(0, 2.4, 2.2), KONBINI_LIGHT, 8.0, 1.5)


# Boteco: cortina, lanternas e placa.
func _build_bar(slot: Node3D) -> void:
	var word := BAR_WORDS[_rng.randi() % BAR_WORDS.size()]
	_block(slot, "Front", Vector3(0, 1.4, 0.05), Vector3(4.6, 2.8, 0.1), Color(0.30, 0.17, 0.10))
	_block(slot, "Doorway", Vector3(0, 1.1, 0.11), Vector3(1.8, 2.2, 0.02), WARM_LIGHT, false, Vector3.ZERO, true)
	for index: int in 4:
		_block(slot, "Curtain", Vector3(-0.66 + index * 0.44, 1.85, 0.14), Vector3(0.4, 0.75, 0.02), Color(0.10, 0.16, 0.40))
	_block(slot, "Sign", Vector3(0, 3.35, 0.1), Vector3(4.6, 0.8, 0.14), Color(0.12, 0.08, 0.07))
	_text(slot, word, Vector3(0, 3.35, 0.18), Vector2(4.0, 0.6), WARM_LIGHT)
	for sign: float in [-1.0, 1.0]:
		_mesh(slot, _sphere, "Lantern", Vector3(sign * 1.55, 2.25, 0.4), Vector3(0.42, 0.56, 0.42), _paint(LANTERN, true))
		_block(slot, "LanternCap", Vector3(sign * 1.55, 2.56, 0.4), Vector3(0.2, 0.06, 0.2), METAL)
		_block(slot, "Window", Vector3(sign * 1.7, 1.2, 0.11), Vector3(0.7, 1.0, 0.02), WARM_LIGHT.darkened(0.25), false, Vector3.ZERO, true)
	if _rng.randf() < 0.35:
		_light(slot, Vector3(0, 2.2, 1.6), LANTERN.lerp(WARM_LIGHT, 0.4), 7.0, 1.2)


# Fundos: porta de serviço, ar-condicionado, cano e janelinha acesa.
func _build_back(slot: Node3D, width: float) -> void:
	var half := minf(width * 0.5 - 0.6, 2.2)
	_block(slot, "ServiceDoor", Vector3(-half * 0.5, 1.1, 0.04), Vector3(1.0, 2.2, 0.08), STEEL.darkened(0.3))
	_block(slot, "AirUnit", Vector3(half * 0.6, 2.9, 0.3), Vector3(0.9, 0.7, 0.55), STEEL)
	_mesh(slot, _cylinder, "Fan", Vector3(half * 0.6, 2.9, 0.59), Vector3(0.28, 0.02, 0.28), _paint(METAL), Vector3(PI * 0.5, 0, 0))
	_block(slot, "Pipe", Vector3(half, 3.5, 0.1), Vector3(0.12, 7.0, 0.12), STEEL.darkened(0.2))
	if _rng.randf() < 0.6:
		_block(slot, "LitWindow", Vector3(-half * 0.2, 4.4, 0.03), Vector3(0.9, 0.7, 0.04), WARM_LIGHT, false, Vector3.ZERO, true)
	if _rng.randf() < 0.4:
		_block(slot, "Crate", Vector3(half * 0.2, 0.3, 0.4), Vector3(0.6, 0.6, 0.6), Color(0.36, 0.28, 0.18))
		_pickup(slot, 1, Vector3(half * 0.2 + 0.7, 0, 0.6))


# Letreiro vertical de neon, perpendicular à fachada, legível dos dois lados.
func _build_blade_sign(slot: Node3D, width: float, height: float, plaza: bool) -> void:
	var accent := ACCENTS[_rng.randi() % ACCENTS.size()]
	var tall := _rng.randf_range(3.6, minf(7.0, height - 7.5))
	var y := _rng.randf_range(6.6 + tall * 0.5, minf(height - 1.0 - tall * 0.5, 14.0))
	if y < 6.6 + tall * 0.5:
		y = 6.6 + tall * 0.5
	var sign := _group(slot, "BladeSign", Vector3(_rng.randf_range(-0.3, 0.3) * width, y, 0.75))
	_block(sign, "Body", Vector3.ZERO, Vector3(0.22, tall, 1.1), METAL)
	_block(sign, "Arm", Vector3(0, tall * 0.5 - 0.2, -0.45), Vector3(0.1, 0.1, 0.6), METAL)
	var word := _vertical(_next_word())
	for face: float in [-1.0, 1.0]:
		_block(sign, "Glow", Vector3(face * 0.115, 0, 0), Vector3(0.02, tall - 0.2, 0.92), accent, false, Vector3.ZERO, true)
		_text(sign, word, Vector3(face * 0.13, 0, 0), Vector2(0.72, tall - 0.6), PAINT_WHITE, Vector3(0, face * PI * 0.5, 0))
	if not plaza and _rng.randf() < 0.3:
		_light(sign, Vector3(0, -tall * 0.3, 0.9), accent)


func _build_small_sign(slot: Node3D) -> void:
	var accent := ACCENTS[_rng.randi() % ACCENTS.size()]
	var sign := _group(slot, "AlleySign", Vector3(_rng.randf_range(-1.5, 1.5), _rng.randf_range(3.6, 5.2), 0.45))
	_block(sign, "Body", Vector3.ZERO, Vector3(0.16, 1.6, 0.6), METAL)
	var word := _vertical(_next_word())
	for face: float in [-1.0, 1.0]:
		_block(sign, "Glow", Vector3(face * 0.085, 0, 0), Vector3(0.02, 1.5, 0.52), accent, false, Vector3.ZERO, true)
		_text(sign, word, Vector3(face * 0.1, 0, 0), Vector2(0.42, 1.3), PAINT_WHITE, Vector3(0, face * PI * 0.5, 0))
	if _rng.randf() < 0.5:
		_light(sign, Vector3(0, -0.5, 0.8), accent, 6.0, 1.4)


func _build_lantern_line(slot: Node3D) -> void:
	_block(slot, "Wire", Vector3(0, 4.3, 1.5), Vector3(0.03, 0.03, 3.0), METAL)
	for index: int in 3:
		_mesh(slot, _sphere, "Lantern", Vector3(0, 4.0, 0.6 + index * 0.9), Vector3(0.3, 0.4, 0.3), _paint(LANTERN, true))


# Poste de rua com transformador e fios até o próximo vão.
func _build_pole(slot: Node3D, width: float) -> void:
	var pole := _group(slot, "UtilityPole", Vector3(-width * 0.5 + 0.3, 0, 1.25))
	_block(pole, "Pole", Vector3(0, 4.4, 0), Vector3(0.22, 8.8, 0.22), Color(0.26, 0.24, 0.22), true)
	_block(pole, "Crossarm", Vector3(0, 8.2, 0), Vector3(0.12, 0.12, 2.0), METAL)
	_block(pole, "Crossarm", Vector3(0, 7.4, 0), Vector3(0.12, 0.12, 1.4), METAL)
	_mesh(pole, _cylinder, "Transformer", Vector3(0, 6.4, 0.32), Vector3(0.34, 0.9, 0.34), _paint(STEEL))
	_block(pole, "StreetLight", Vector3(0, 5.4, 0.75), Vector3(0.36, 0.1, 0.9), WARM_LIGHT, false, Vector3.ZERO, true)
	for offset: float in [-0.9, 0.0, 0.9]:
		_block(pole, "Wire", Vector3(SLOT * 1.5, 8.25, offset), Vector3(SLOT * 3.0, 0.025, 0.025), Color(0.03, 0.03, 0.04))
	_block(pole, "DropWire", Vector3(0.9, 7.0, -0.6), Vector3(0.025, 0.025, 2.6), Color(0.03, 0.03, 0.04), false, Vector3(0.5, 0.6, 0))


# --- telhados andáveis: escadas metálicas e passarelas -------------------------------

func _build_rooftop_routes(routes: Node3D) -> void:
	# Inclinação abaixo de 30° (limite de piso do herói).
	# Norte: escada ao lado da avenida até o telhado de 6 m e passarela sobre a avenida.
	_build_stairs(routes, Vector3(-4.2, 0, -33.0), Vector3(-4.2, 6.0, -44.0), 1.6)
	_build_catwalk(routes, Vector3(0, 6.0, -45.0), Vector3(10.6, 0, 2.0))
	# Sul: escada dentro do beco até o telhado de 7 m e passarela sobre o beco.
	_build_stairs(routes, Vector3(17.75, 0, 33.0), Vector3(17.75, 7.0, 46.0), 1.3)
	_build_catwalk(routes, Vector3(18.5, 7.0, 47.0), Vector3(3.6, 0, 2.0))


func _build_stairs(routes: Node3D, bottom: Vector3, top: Vector3, width: float) -> void:
	var run := top - bottom
	var length := run.length()
	var pitch := atan2(run.y, absf(run.z)) * (1.0 if run.z < 0.0 else -1.0)
	var stairs := _group(routes, "MetalStairs", (bottom + top) * 0.5 - Vector3(0, 0.12, 0))
	stairs.rotation.x = pitch
	_block(stairs, "Ramp", Vector3.ZERO, Vector3(width, 0.24, length), STEEL, true)
	for index: int in int(length / 0.7):
		_block(stairs, "Tread", Vector3(0, 0.13, -length * 0.5 + 0.35 + index * 0.7), Vector3(width - 0.1, 0.03, 0.12), PAINT_YELLOW)
	for sign: float in [-1.0, 1.0]:
		_block(stairs, "Rail", Vector3(sign * width * 0.5, 1.0, 0), Vector3(0.06, 0.06, length), STEEL.lightened(0.2))
		for index: int in 5:
			_block(stairs, "RailPost", Vector3(sign * width * 0.5, 0.5, -length * 0.5 + (index + 0.5) * length / 5.0), Vector3(0.05, 1.0, 0.05), STEEL)
	# Pilares até o chão.
	for part: float in [0.35, 0.7]:
		var at := bottom + run * part
		_block(routes, "StairPost", Vector3(at.x, at.y * 0.5 - 0.1, at.z), Vector3(0.14, at.y - 0.2, 0.14), METAL)


func _build_catwalk(routes: Node3D, center: Vector3, size: Vector3) -> void:
	var walk := _group(routes, "Catwalk", center)
	_block(walk, "Deck", Vector3(0, -0.12, 0), Vector3(size.x, 0.24, size.z), STEEL, true)
	for sign: float in [-1.0, 1.0]:
		_block(walk, "Rail", Vector3(0, 1.0, sign * size.z * 0.5), Vector3(size.x, 0.06, 0.06), STEEL.lightened(0.2))
		_block(walk, "MidRail", Vector3(0, 0.55, sign * size.z * 0.5), Vector3(size.x, 0.04, 0.04), STEEL)
		_block(walk, "Edge", Vector3(0, 0.02, sign * (size.z * 0.5 - 0.1)), Vector3(size.x, 0.02, 0.2), PAINT_YELLOW)
		for index: int in int(size.x / 1.7) + 1:
			_block(walk, "RailPost", Vector3(-size.x * 0.5 + index * size.x / maxf(1.0, float(int(size.x / 1.7))), 0.5, sign * size.z * 0.5),
					Vector3(0.05, 1.0, 0.05), STEEL)
	_block(walk, "Beam", Vector3(0, -0.4, 0), Vector3(size.x, 0.3, 0.2), METAL)


# --- praça: telões e mobiliário -------------------------------------------------------

func _build_screens(screens: Node3D, side_index: int) -> void:
	match side_index:
		0:
			_build_ranking_board(screens, Vector3(0, 13.4, 0.2))
			_build_portrait(screens, Vector3(-25.0, 13.0, 0.2))
			_build_portrait(screens, Vector3(25.0, 13.0, 0.2))
		1:
			_build_ad(screens, Vector3(0, 12.4, 0.2), Vector2(19.0, 6.0), "CONFIANÇA É PODER",
					Color(1.0, 0.82, 0.18), Color(0.86, 0.26, 0.10), true)
			_build_portrait(screens, Vector3(-24.0, 13.0, 0.2))
			_build_portrait(screens, Vector3(24.5, 13.0, 0.2))
		2:
			_build_ad(screens, Vector3(-2.0, 11.6, 0.2), Vector2(12.0, 5.0), "AO VIVO\nPRAÇA DO ÍNDICE",
					Color(0.95, 0.25, 0.30), Color(0.38, 0.04, 0.12))
			_build_portrait(screens, Vector3(17.5, 13.0, 0.2))
			_build_ad(screens, Vector3(25.0, 9.6, 0.2), Vector2(7.0, 3.0), "CAFÉ PEDESTAL\no sabor do 1º lugar",
					Color(0.45, 0.28, 0.18), Color(0.18, 0.09, 0.05))
		3:
			_build_portrait(screens, Vector3(-13.0, 13.0, 0.2))
			_build_ad(screens, Vector3(3.0, 11.8, 0.2), Vector2(14.0, 5.2),
					"SEU HERÓI CAIU NO RANKING?\nTROQUE DE HERÓI.", Color(0.20, 0.82, 0.62), Color(0.04, 0.26, 0.30))
			_build_ad(screens, Vector3(-24.5, 10.4, 0.2), Vector2(7.0, 3.4), "HOJE 20H\nTOP 10 AO VIVO",
					Color(0.48, 0.30, 0.82), Color(0.12, 0.06, 0.30))


func _frame(parent: Node, size: Vector2, gantry: bool = false) -> void:
	_block(parent, "Frame", Vector3(0, 0, -0.12), Vector3(size.x + 0.6, size.y + 0.6, 0.24), METAL)
	if gantry:
		# Pórtico sobre a boca da avenida: pilares até o chão.
		for sign: float in [-1.0, 1.0]:
			var drop: float = parent.position.y + size.y * 0.5
			_block(parent, "Pylon", Vector3(sign * (size.x * 0.5 + 0.1), size.y * 0.5 - drop * 0.5, -0.5), Vector3(0.5, drop, 0.5), METAL)
	else:
		for sign: float in [-1.0, 1.0]:
			_block(parent, "Bracket", Vector3(sign * size.x * 0.3, -size.y * 0.5 - 0.9, -0.12), Vector3(0.3, 1.5, 0.2), METAL)


func _build_ad(parent: Node, at: Vector3, size: Vector2, text: String, top: Color, bottom: Color,
		gantry: bool = false) -> void:
	var ad := _group(parent, "Ad", at)
	_frame(ad, size, gantry)
	_panel(ad, "Screen", Vector3(0, 0, 0.02), size, top, bottom)
	_text(ad, text, Vector3(0, 0, 0.06), size * Vector2(0.86, 0.66), PAINT_WHITE)


func _build_ranking_board(parent: Node, at: Vector3) -> void:
	var size := Vector2(16.0, 10.0)
	var board := _group(parent, "RankingBoard", at)
	_frame(board, size, true)
	_panel(board, "Screen", Vector3(0, 0, 0.02), size, Color(0.07, 0.16, 0.36), Color(0.02, 0.04, 0.12))
	_block(board, "Header", Vector3(0, 3.95, 0.04), Vector3(16.0, 1.7, 0.04), INDEX_BLUE, false, Vector3.ZERO, true)
	_text(board, "ÍNDICE DE CONFIANÇA", Vector3(-1.6, 3.95, 0.08), Vector2(10.5, 1.0), PAINT_WHITE)
	_block(board, "LiveTag", Vector3(6.3, 3.95, 0.07), Vector3(2.6, 0.9, 0.02), Color(0.92, 0.16, 0.2), false, Vector3.ZERO, true)
	_text(board, "AO VIVO", Vector3(6.3, 3.95, 0.1), Vector2(2.2, 0.6), PAINT_WHITE)
	var live := Node3D.new()
	live.name = "LiveRanking"
	live.set_script(load("res://scripts/world/trust_billboard.gd"))
	live.set(&"ranking", load("res://data/world/hero_ranking.tres"))
	live.set(&"rows", 5)
	live.set(&"row_height", 1.42)
	live.set(&"width", 14.2)
	live.set(&"font_size", 96)
	live.set(&"pixel_size", 0.0095)
	live.position = Vector3(0, 2.25, 0.08)
	board.add_child(live, true)


func _build_portrait(parent: Node, at: Vector3) -> void:
	var hero: Array = HEROES[_hero_index % HEROES.size()]
	_hero_index += 1
	var size := Vector2(5.4, 9.4)
	var portrait := _group(parent, "Portrait", at)
	_frame(portrait, size)
	_panel(portrait, "Screen", Vector3(0, 0, 0.02), size, hero[2], hero[3])
	var white := _paint(Color.WHITE, true)
	var emblem := _group(portrait, "Emblem", Vector3(0, 1.5, 0.08))
	match hero[1]:
		"triangle":
			_mesh(emblem, _prism, "Shape", Vector3.ZERO, Vector3(3.0, 2.8, 0.04), white)
		"diamond":
			_mesh(emblem, _box, "Shape", Vector3.ZERO, Vector3(2.2, 2.2, 0.04), white, Vector3(0, 0, PI * 0.25))
		"block":
			_mesh(emblem, _box, "Shape", Vector3(0, -0.5, 0), Vector3(2.8, 1.5, 0.04), white)
			_mesh(emblem, _box, "Shape", Vector3(0, 0.75, 0), Vector3(1.5, 1.0, 0.04), white)
		"disc":
			_mesh(emblem, _cylinder, "Shape", Vector3.ZERO, Vector3(1.0, 0.02, 1.0), white, Vector3(PI * 0.5, 0, 0))
			for ray: int in 8:
				var angle := ray * TAU / 8.0
				_mesh(emblem, _box, "Ray", Vector3(cos(angle), sin(angle), 0) * 1.55, Vector3(0.5, 0.16, 0.04),
						white, Vector3(0, 0, angle))
		"bolt":
			_mesh(emblem, _prism, "Shape", Vector3(0.25, 0.65, 0), Vector3(1.3, 1.9, 0.04), white, Vector3(0, 0, PI + 0.3))
			_mesh(emblem, _prism, "Shape", Vector3(-0.25, -0.65, 0), Vector3(1.3, 1.9, 0.04), white, Vector3(0, 0, PI + 0.3))
		"ring":
			_mesh(emblem, _torus, "Shape", Vector3.ZERO, Vector3(1.5, 0.04, 1.5), white, Vector3(PI * 0.5, 0, 0))
	_block(portrait, "NameBand", Vector3(0, -2.6, 0.05), Vector3(size.x, 1.5, 0.02), Color(0.04, 0.04, 0.07), false, Vector3.ZERO, true)
	_text(portrait, hero[0], Vector3(0, -2.6, 0.09), Vector2(4.8, 0.95), PAINT_WHITE)
	_text(portrait, "TOP 10 • HERÓI OFICIAL", Vector3(0, -3.85, 0.06), Vector2(4.6, 0.42), PAINT_WHITE)


# Mobiliário da praça, só onde há prédio atrás (as bocas das ruas ficam livres).
func _build_props(props: Node3D, side_index: int) -> void:
	var side := props.get_parent() as Node3D
	var kinds: Array[String] = ["bench", "totem", "vending", "bench"]
	var spots: Array[float] = [-24.0, -18.0, -12.0, -6.0, 0.0, 6.0, 12.0, 18.0, 24.0]
	for index: int in spots.size():
		var behind: Vector3 = side.transform * Vector3(spots[index], 0, -2.0)
		if not _in_any_lot(behind):
			continue
		if index % 2 == 0:
			_build_lamp(props, Vector3(spots[index], 0, 2.5))
			continue
		var kind := kinds[(index / 2 + side_index) % kinds.size()]
		if side_index == 3 and index == 1:
			kind = "van"
		elif side_index == 2 and index == 5:
			kind = "kiosk"
		match kind:
			"bench":
				_build_bench(props, Vector3(spots[index], 0, 1.3))
			"totem":
				_build_totem(props, Vector3(spots[index], 0, 1.7))
			"vending":
				_build_vending(props, Vector3(spots[index], 0, 0.55))
			"van":
				_build_van(props, Vector3(spots[index], 0, 2.2))
			"kiosk":
				_build_kiosk(props, Vector3(spots[index], 0, 1.6))


func _build_lamp(parent: Node, at: Vector3) -> void:
	var lamp := _group(parent, "Lamp", at)
	_block(lamp, "Pole", Vector3(0, 3.3, 0), Vector3(0.16, 6.6, 0.16), METAL, true)
	_block(lamp, "Base", Vector3(0, 0.25, 0), Vector3(0.34, 0.5, 0.34), METAL)
	_block(lamp, "Arm", Vector3(0, 6.5, 0.75), Vector3(0.1, 0.1, 1.6), METAL)
	_block(lamp, "Light", Vector3(0, 6.38, 1.4), Vector3(0.42, 0.12, 0.6), WARM_LIGHT, false, Vector3.ZERO, true)
	_block(lamp, "Banner", Vector3(0, 4.3, -0.42), Vector3(0.04, 1.7, 0.62), INDEX_BLUE)
	_block(lamp, "BannerBar", Vector3(0, 4.9, -0.42), Vector3(0.05, 0.22, 0.62), PAINT_YELLOW, false, Vector3.ZERO, true)


func _build_bench(parent: Node, at: Vector3) -> void:
	var bench := _group(parent, "Bench", at)
	_block(bench, "Seat", Vector3(0, 0.45, 0), Vector3(2.0, 0.1, 0.55), Color(0.45, 0.30, 0.20), true)
	_block(bench, "Back", Vector3(0, 0.85, -0.25), Vector3(2.0, 0.5, 0.08), Color(0.45, 0.30, 0.20))
	for sign: float in [-1.0, 1.0]:
		_block(bench, "Leg", Vector3(sign * 0.85, 0.22, 0), Vector3(0.1, 0.44, 0.5), METAL)
	_block(bench, "Bin", Vector3(1.7, 0.45, 0), Vector3(0.5, 0.9, 0.5), Color(0.14, 0.42, 0.32), true)
	_block(bench, "BinLid", Vector3(1.7, 0.94, 0), Vector3(0.56, 0.08, 0.56), METAL)
	_pickup(bench, 1, Vector3(2.35, 0, 0.3))


func _build_totem(parent: Node, at: Vector3) -> void:
	var totem := _group(parent, "Totem", at)
	_block(totem, "Body", Vector3(0, 1.6, 0), Vector3(1.0, 3.2, 0.3), METAL, true)
	_panel(totem, "Screen", Vector3(0, 1.9, 0.16), Vector2(0.84, 2.2), Color(0.12, 0.6, 0.98), Color(0.04, 0.12, 0.4))
	_text(totem, "ÍNDICE\nAO VIVO", Vector3(0, 2.45, 0.18), Vector2(0.7, 0.7), PAINT_WHITE)
	for index: int in 3:
		_block(totem, "Bar", Vector3(-0.22 + index * 0.22, 1.2 + index * 0.14, 0.18),
				Vector3(0.16, 0.36 + index * 0.28, 0.02), PAINT_YELLOW, false, Vector3.ZERO, true)


func _build_vending(parent: Node, at: Vector3) -> void:
	var machine := _group(parent, "Vending", at)
	var accent := ACCENTS[_rng.randi() % ACCENTS.size()]
	_block(machine, "Body", Vector3(0, 1.0, 0), Vector3(1.1, 2.0, 0.75), accent.darkened(0.2), true)
	_block(machine, "Glass", Vector3(-0.12, 1.25, 0.385), Vector3(0.7, 1.2, 0.02), KONBINI_LIGHT, false, Vector3.ZERO, true)
	for row: int in 3:
		for column: int in 4:
			_block(machine, "Can", Vector3(-0.36 + column * 0.16, 0.85 + row * 0.38, 0.4), Vector3(0.1, 0.22, 0.01),
					ACCENTS[(row + column) % ACCENTS.size()])
	_block(machine, "Slot", Vector3(0, 0.32, 0.385), Vector3(0.85, 0.22, 0.02), METAL)
	_pickup(machine, 0, Vector3(0.2, 0, 0.85))


func _build_kiosk(parent: Node, at: Vector3) -> void:
	var kiosk := _group(parent, "Kiosk", at)
	_pickup(kiosk, 2, Vector3(2.3, 0, 0.9), 0.5)
	_pickup(kiosk, 0, Vector3(-2.1, 0, 1.0))
	_block(kiosk, "Counter", Vector3(0, 0.6, 0), Vector3(3.2, 1.2, 1.6), Color(0.70, 0.68, 0.64), true)
	_block(kiosk, "Stripe", Vector3(0, 0.6, 0.81), Vector3(3.2, 0.36, 0.02), ACCENTS[0], false, Vector3.ZERO, true)
	for sign: float in [-1.0, 1.0]:
		_block(kiosk, "Post", Vector3(sign * 1.5, 1.95, 0.7), Vector3(0.1, 1.5, 0.1), METAL)
	_block(kiosk, "Roof", Vector3(0, 2.8, 0.1), Vector3(3.8, 0.16, 2.3), ACCENTS[0].darkened(0.3))
	_block(kiosk, "RoofSign", Vector3(0, 3.35, 0.9), Vector3(3.4, 0.8, 0.1), PAINT_YELLOW, false, Vector3.ZERO, true)
	_text(kiosk, "BANCA DO RANKING", Vector3(0, 3.35, 0.96), Vector2(3.1, 0.5), METAL)
	for index: int in 5:
		_block(kiosk, "Magazine", Vector3(-1.2 + index * 0.6, 1.3, 0.55), Vector3(0.44, 0.04, 0.6),
				ACCENTS[(index + 1) % ACCENTS.size()], false, Vector3(0.5, 0, 0))


func _build_van(parent: Node, at: Vector3) -> void:
	var van := _group(parent, "BroadcastVan", at)
	_pickup(van, 2, Vector3(1.2, 0, 1.7), -0.4)
	_block(van, "Body", Vector3(0.6, 1.5, 0), Vector3(4.2, 2.2, 2.1), Color(0.80, 0.82, 0.86), true)
	_block(van, "Cab", Vector3(-2.2, 1.15, 0), Vector3(1.5, 1.5, 2.0), Color(0.80, 0.82, 0.86), true)
	_block(van, "Windshield", Vector3(-2.75, 1.45, 0), Vector3(0.45, 0.7, 1.8), GLASS.darkened(0.5), false, Vector3(0, 0, -0.35))
	_block(van, "Stripe", Vector3(0.6, 1.25, 1.06), Vector3(4.2, 0.5, 0.02), INDEX_BLUE, false, Vector3.ZERO, true)
	_text(van, "TV ÍNDICE", Vector3(0.6, 1.95, 1.07), Vector2(3.4, 0.55), INDEX_BLUE)
	for x: float in [-2.1, 1.6]:
		for sign: float in [-1.0, 1.0]:
			_mesh(van, _cylinder, "Wheel", Vector3(x, 0.42, sign * 0.95), Vector3(0.42, 0.12, 0.42),
					_paint(Color(0.05, 0.05, 0.07)), Vector3(PI * 0.5, 0, 0))
	_block(van, "Mast", Vector3(1.6, 3.5, 0), Vector3(0.12, 1.8, 0.12), METAL)
	_mesh(van, _sphere, "Dish", Vector3(1.6, 4.5, 0.15), Vector3(0.9, 0.9, 0.25), _paint(Color(0.76, 0.78, 0.82)), Vector3(-0.5, 0, 0))
	_block(van, "Light", Vector3(-0.6, 2.68, 0), Vector3(0.5, 0.16, 1.2), Color(0.95, 0.2, 0.25), false, Vector3.ZERO, true)


# --- borda da cidade, horizonte, aéreo ---------------------------------------------------

func _build_outskirts(outskirts: Node3D) -> void:
	var frames: Array[Node3D] = [
		_group(outskirts, "North", Vector3(0, 0, -CITY), 0.0),
		_group(outskirts, "South", Vector3(0, 0, CITY), PI),
		_group(outskirts, "West", Vector3(-CITY, 0, 0), PI * 0.5),
		_group(outskirts, "East", Vector3(CITY, 0, 0), -PI * 0.5),
	]
	for frame: Node3D in frames:
		# Parede invisível no limite e fileira de prédios (eixos: +Z para dentro).
		_solid(frame, "Limit", Vector3(0, 15, -1.0), Vector3(CITY * 2.0 + 28.0, 30.0, 2.0))
		var x := -84.0
		while x < 84.0:
			var width := _rng.randf_range(10.0, 18.0)
			var height := _rng.randf_range(26.0, 62.0)
			var color := BUILDING_COLORS[_rng.randi() % BUILDING_COLORS.size()]
			_mesh(frame, _box, "Building", Vector3(x + width * 0.5, height * 0.5, -7.2), Vector3(width - 0.3, height, 14.0),
					_building_material(color, 0.3 + 0.1 * (_rng.randi() % 3), Vector2(2.4, 3.2), 5.0))
			_block(frame, "ShopBand", Vector3(x + width * 0.5, 3.6, 0.05), Vector3(width - 1.0, 0.9, 0.12),
					ACCENTS[_rng.randi() % ACCENTS.size()], false, Vector3.ZERO, true)
			_block(frame, "ShopGlass", Vector3(x + width * 0.5, 1.6, 0.04), Vector3(width - 2.0, 2.4, 0.08), GLASS.darkened(0.35), false, Vector3.ZERO, true)
			if _rng.randf() < 0.6:
				var accent := ACCENTS[_rng.randi() % ACCENTS.size()]
				var tall := _rng.randf_range(5.0, 9.0)
				var sign := _group(frame, "BladeSign", Vector3(x + width * 0.5, 9.0 + tall * 0.5, 0.75))
				_block(sign, "Body", Vector3.ZERO, Vector3(0.22, tall, 1.1), METAL)
				var word := _vertical(_next_word())
				for face: float in [-1.0, 1.0]:
					_block(sign, "Glow", Vector3(face * 0.115, 0, 0), Vector3(0.02, tall - 0.2, 0.92), accent, false, Vector3.ZERO, true)
					_text(sign, word, Vector3(face * 0.13, 0, 0), Vector2(0.72, tall - 0.6), PAINT_WHITE, Vector3(0, face * PI * 0.5, 0))
			x += width
		# Horizonte: torres altas e pálidas.
		x = -120.0
		while x < 120.0:
			var width := _rng.randf_range(14.0, 24.0)
			var height := _rng.randf_range(70.0, 150.0)
			var color := BUILDING_COLORS[_rng.randi() % BUILDING_COLORS.size()].lerp(Color(0.10, 0.13, 0.26), 0.6)
			_mesh(frame, _box, "Skyline", Vector3(x + width * 0.5, height * 0.5, -36.0 - _rng.randf_range(0.0, 20.0)),
					Vector3(width - 1.0, height, 16.0), _building_material(color, 0.22, Vector2(3.2, 4.2), 0.0))
			if _rng.randf() < 0.5:
				_block(frame, "Beacon", Vector3(x + width * 0.5, height + 1.0, -40.0), Vector3(0.8, 0.8, 0.8), Color(1.0, 0.15, 0.2), false, Vector3.ZERO, true)
			x += width

	# Torre de transmissão ao longe (forma genérica: mastro treliçado com anéis).
	var tower := _group(outskirts, "BroadcastTower", Vector3(64.0, 0, -150.0))
	_mesh(tower, _cylinder, "Base", Vector3(0, 40.0, 0), Vector3(9.0, 80.0, 9.0), _paint(Color(0.16, 0.18, 0.28)))
	_mesh(tower, _cylinder, "Deck", Vector3(0, 84.0, 0), Vector3(15.0, 8.0, 15.0), _paint(Color(0.22, 0.24, 0.36)))
	_mesh(tower, _cylinder, "DeckLight", Vector3(0, 84.0, 0), Vector3(15.2, 1.2, 15.2), _paint(INDEX_BLUE, true))
	_mesh(tower, _cylinder, "Mast", Vector3(0, 125.0, 0), Vector3(2.4, 74.0, 2.4), _paint(Color(0.16, 0.18, 0.28)))
	for ring: int in 4:
		_mesh(tower, _cylinder, "RingLight", Vector3(0, 100.0 + ring * 14.0, 0), Vector3(3.0, 0.8, 3.0), _paint(Color(1.0, 0.25, 0.3), true))


func _build_overhead(overhead: Node3D) -> void:
	# Varais de bandeirolas (sem colisão) cruzando a praça.
	for z: float in [-13.0, 11.0]:
		var line := _group(overhead, "PennantLine", Vector3(0, 7.3, z))
		_block(line, "Cable", Vector3.ZERO, Vector3(60.4, 0.04, 0.04), METAL)
		for index: int in 39:
			_mesh(line, _prism, "Pennant", Vector3(-28.5 + index * 1.5, -0.36, 0), Vector3(0.6, 0.7, 0.03),
					_paint(ACCENTS[index % ACCENTS.size()]), Vector3(0, 0, PI))
	for x: float in [-17.0, 17.0]:
		var line := _group(overhead, "PennantLine", Vector3(x, 7.9, 0), PI * 0.5)
		_block(line, "Cable", Vector3.ZERO, Vector3(60.4, 0.04, 0.04), METAL)
		for index: int in 39:
			_mesh(line, _prism, "Pennant", Vector3(-28.5 + index * 1.5, -0.36, 0), Vector3(0.6, 0.7, 0.03),
					_paint(ACCENTS[(index + 3) % ACCENTS.size()]), Vector3(0, 0, PI))

	# Dirigível do Índice com faixa.
	var blimp := _group(overhead, "Blimp", Vector3(-24.0, 62.0, -70.0), 0.35)
	_mesh(blimp, _sphere, "Hull", Vector3.ZERO, Vector3(22.0, 7.0, 7.0), _paint(Color(0.80, 0.82, 0.88)))
	_mesh(blimp, _sphere, "Stripe", Vector3.ZERO, Vector3(22.1, 2.4, 7.1), _paint(INDEX_BLUE, true))
	_block(blimp, "Gondola", Vector3(0, -3.9, 0), Vector3(5.0, 1.4, 1.8), METAL)
	_block(blimp, "FinTop", Vector3(9.2, 2.0, 0), Vector3(3.2, 3.4, 0.25), INDEX_BLUE)
	_block(blimp, "FinSide", Vector3(9.2, 0, 0), Vector3(3.2, 0.25, 6.4), INDEX_BLUE)
	_panel(blimp, "Banner", Vector3(0, -8.2, 0), Vector2(15.0, 3.6), Color(1.0, 0.82, 0.18), Color(0.92, 0.48, 0.10))
	_panel(blimp, "BannerBack", Vector3(0, -8.2, -0.02), Vector2(15.0, 3.6), Color(1.0, 0.82, 0.18),
			Color(0.92, 0.48, 0.10), Vector3(0, PI, 0))
	_text(blimp, "QUEM É O Nº 1?", Vector3(0, -8.2, 0.08), Vector2(13.0, 2.2), METAL)
	for sign: float in [-1.0, 1.0]:
		_block(blimp, "Rope", Vector3(sign * 6.0, -5.4, 0), Vector3(0.06, 2.4, 0.06), METAL)


# --- vestir os blocos de jogo que já existem em main.tscn --------------------------

func _build_podium(podium: Node3D) -> void:
	# LowBox, MidBox e HighBox (x = -5) viram o pódio do ranking: 3º, 2º, 1º.
	var steps: Array[Array] = [
		[Vector3(-5, 0.4, 2), Vector3(2.5, 0.8, 3), "3", Color(0.80, 0.50, 0.28)],
		[Vector3(-5, 0.95, -2), Vector3(3, 1.9, 3), "2", Color(0.78, 0.80, 0.84)],
		[Vector3(-5, 1.65, -6.5), Vector3(4, 3.3, 4), "1", Color(1.0, 0.80, 0.16)],
	]
	for step: Array in steps:
		var center: Vector3 = step[0]
		var size: Vector3 = step[1]
		var medal: Color = step[3]
		var top := center.y + size.y * 0.5
		var number := minf(size.y - 0.3, 2.0)
		_block(podium, "Carpet", Vector3(center.x, top + 0.012, center.z), Vector3(size.x - 0.3, 0.02, size.z - 0.3), Color(0.70, 0.12, 0.16))
		for sign: float in [-1.0, 1.0]:
			_block(podium, "Trim", Vector3(center.x + sign * (size.x * 0.5 + 0.012), top - 0.12, center.z),
					Vector3(0.02, 0.24, size.z), medal, false, Vector3.ZERO, true)
			_text(podium, step[2], Vector3(center.x + sign * (size.x * 0.5 + 0.02), top - 0.26 - number * 0.5, center.z),
					Vector2(2.0, number), medal, Vector3(0, sign * PI * 0.5, 0))
		_block(podium, "Trim", Vector3(center.x, top - 0.12, center.z + size.z * 0.5 + 0.012),
				Vector3(size.x, 0.24, 0.02), medal, false, Vector3.ZERO, true)
		_text(podium, step[2], Vector3(center.x, top - 0.26 - number * 0.5, center.z + size.z * 0.5 + 0.02),
				Vector2(2.0, number), medal)
	_text(podium, "PÓDIO DO ÍNDICE", Vector3(-2.98, 0.42, -6.5), Vector2(3.4, 0.55), PAINT_WHITE, Vector3(0, PI * 0.5, 0))


func _build_stage(stage: Node3D) -> void:
	# Rampas e decks (x de 4 a 9) viram o palco de transmissão.
	var ramps: Array[Array] = [
		[Vector3(4, 0.52, 1), 0.279253, Vector3(3, 0.3, 5)],
		[Vector3(9, 1.35, -3), 0.383972, Vector3(3.5, 0.35, 8)],
	]
	for ramp: Array in ramps:
		var size: Vector3 = ramp[2]
		var guide := _group(stage, "RampTrim", ramp[0])
		guide.rotation.x = ramp[1]
		for sign: float in [-1.0, 1.0]:
			_block(guide, "Edge", Vector3(sign * (size.x * 0.5 - 0.12), size.y * 0.5 + 0.012, 0),
					Vector3(0.24, 0.02, size.z), PAINT_YELLOW)
		for index: int in int(size.z) - 1:
			_block(guide, "Grip", Vector3(0, size.y * 0.5 + 0.012, -size.z * 0.5 + 1.0 + index),
					Vector3(size.x - 0.7, 0.02, 0.1), METAL)
	_block(stage, "DeckSkirt", Vector3(4, 1.2, -1.338), Vector3(3.0, 0.3, 0.02), INDEX_BLUE, false, Vector3.ZERO, true)
	_block(stage, "DeckTop", Vector3(4, 1.372, -3), Vector3(2.7, 0.02, 3.0), Color(0.14, 0.16, 0.22))
	_block(stage, "StageTop", Vector3(9, 3.012, -9), Vector3(3.7, 0.02, 4.7), Color(0.14, 0.16, 0.22))
	_block(stage, "StageSkirt", Vector3(6.988, 2.55, -9), Vector3(0.02, 0.7, 5.0), INDEX_BLUE, false, Vector3.ZERO, true)
	_text(stage, "PALCO DO ÍNDICE", Vector3(6.97, 2.55, -9), Vector2(4.4, 0.46), PAINT_WHITE, Vector3(0, -PI * 0.5, 0))
	var screen := _group(stage, "StageScreen", Vector3(9, 4.9, -11.3))
	_block(screen, "Frame", Vector3(0, 0, -0.08), Vector3(3.9, 3.1, 0.16), METAL)
	_panel(screen, "Screen", Vector3(0, 0, 0.02), Vector2(3.6, 2.8), Color(0.95, 0.25, 0.30), Color(0.30, 0.04, 0.16))
	_text(screen, "AO VIVO", Vector3(0, 0.55, 0.05), Vector2(3.0, 0.8), PAINT_WHITE)
	_text(screen, "a praça inteira\nestá vendo", Vector3(0, -0.6, 0.05), Vector2(3.0, 0.9), PAINT_YELLOW)
	for sign: float in [-1.0, 1.0]:
		_block(stage, "Truss", Vector3(9 + sign * 1.9, 5.0, -11.35), Vector3(0.14, 4.0, 0.14), METAL)
		_block(stage, "Spot", Vector3(9 + sign * 1.5, 6.85, -11.2), Vector3(0.4, 0.3, 0.4), WARM_LIGHT, false, Vector3.ZERO, true)
	_block(stage, "TrussTop", Vector3(9, 7.0, -11.35), Vector3(4.0, 0.14, 0.14), METAL)


func _build_corridor(scaffolds: Node3D) -> void:
	# Plataformas do corredor (z = 20) viram andaimes de outdoor.
	var platforms: Array[Array] = [
		[Vector3(-18, 0.4, 20), Vector3(4, 0.8, 2), ""],
		[Vector3(-12, 1.8, 20), Vector3(3, 0.6, 2), ""],
		[Vector3(-5, 4.5, 20), Vector3(3.5, 0.6, 2), "CONFIE."],
		[Vector3(3, 2.9, 20), Vector3(4, 0.6, 2), "VOTE HOJE"],
		[Vector3(13, 3.6, 20), Vector3(3, 0.6, 2), "QUEM É O Nº 1?"],
		[Vector3(19, 1.4, 20), Vector3(4.5, 0.6, 2), ""],
	]
	for index: int in platforms.size():
		var center: Vector3 = platforms[index][0]
		var size: Vector3 = platforms[index][1]
		var text: String = platforms[index][2]
		var bottom := center.y - size.y * 0.5
		var back := center.z + size.z * 0.5 - 0.1
		for face: float in [-1.0, 1.0]:
			_block(scaffolds, "Hazard", Vector3(center.x, center.y + size.y * 0.5 - 0.09, center.z + face * (size.z * 0.5 + 0.012)),
					Vector3(size.x, 0.18, 0.02), PAINT_YELLOW, false, Vector3.ZERO, true)
		if bottom < 0.3:
			continue
		for sign: float in [-1.0, 1.0]:
			_block(scaffolds, "Leg", Vector3(center.x + sign * (size.x * 0.5 - 0.15), bottom * 0.5, back),
					Vector3(0.12, bottom, 0.12), METAL)
		_block(scaffolds, "Brace", Vector3(center.x, bottom * 0.5, back), Vector3(0.07, Vector2(size.x - 0.3, bottom).length(), 0.07),
				METAL, false, Vector3(0, 0, atan2(size.x - 0.3, bottom)))
		if text != "":
			var accent := ACCENTS[(index * 2) % ACCENTS.size()]
			var sign_y := bottom - 0.75
			_block(scaffolds, "SignFrame", Vector3(center.x, sign_y, back), Vector3(size.x - 0.2, 1.2, 0.08), METAL)
			for face: float in [-1.0, 1.0]:
				_panel(scaffolds, "Sign", Vector3(center.x, sign_y, back + face * 0.05), Vector2(size.x - 0.4, 1.0),
						accent, accent.darkened(0.5), Vector3(0, 0.0 if face > 0.0 else PI, 0))
				_text(scaffolds, text, Vector3(center.x, sign_y, back + face * 0.07), Vector2(size.x - 0.8, 0.6),
						PAINT_WHITE, Vector3(0, 0.0 if face > 0.0 else PI, 0))
