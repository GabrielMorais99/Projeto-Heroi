extends SceneTree

# Gera scenes/world/hero_city.tscn: os quatro bairros de Vitrine em volta
# da Praça do Índice. A praça e os blocos de jogo ficam em scenes/main.tscn.
# Uso: godot_console --headless --path . -s tools/build_hero_city.gd

const OUT: String = "res://scenes/world/hero_city.tscn"
const PLAZA: float = 30.0
const BLOCK_END: float = 62.0
const CITY: float = 70.0
const SLOT: float = 6.0

const PLAZA_LINE := Color(0.16, 0.18, 0.25)
# Um pouco mais claro que o preto da noite, para as manchas pintadas aparecerem.
const ASPHALT := Color(0.13, 0.14, 0.19)
const SIDEWALK := Color(0.34, 0.36, 0.44)
const CURB := Color(0.20, 0.21, 0.27)
# Tipos do painted_surface.gdshader (uniform `surface`).
const SURFACE_ASPHALT: int = 0
const SURFACE_PAVING: int = 1
const SURFACE_PAINT: int = 2
const SURFACE_CONCRETE: int = 3
const PAINT_WHITE := Color(0.92, 0.93, 0.95)
const PAINT_YELLOW := Color(0.98, 0.78, 0.12)
const METAL := Color(0.13, 0.14, 0.19)
const STEEL := Color(0.30, 0.33, 0.40)
const GLASS := Color(0.62, 0.88, 0.98)
const WARM_LIGHT := Color(1.0, 0.90, 0.58)
const DISPLAY_LIGHT := Color(0.93, 0.98, 1.0)
const INDEX_BLUE := Color(0.10, 0.52, 0.95)
const AC_COLOR := Color(0.52, 0.55, 0.60)
# Grade de janelas dos prédios: a mesma conta do building.gdshader (ver _window_grid).
const WINDOW_FILL := Vector2(0.62, 0.55)
const WINDOW_EDGE_MARGIN: float = 0.6
const WINDOW_TOP_MARGIN: float = 0.8
const BLOCK_WINDOW_CELL := Vector2(2.4, 3.2)
const AC_CHANCE: float = 0.12
const BALCONY_CHANCE: float = 0.35
# Grafite e pôsteres rasgados (tarefa 041): ver graffiti.gdshader e torn_poster.gdshader.
const TEAR_CHANCE_COLUMN: float = 0.35
const TEAR_CHANCE_WALL: float = 0.2
const GRAFFITI_BACK_CHANCE: float = 0.55
const GRAFFITI_PIECE_RATIO: float = 0.7
const GRAFFITI_SET_PIECE_RATIO: float = 0.6
# Peça: fill_a (em cima), fill_b (embaixo), contorno e halo.
const GRAFFITI_PALETTES: Array[Array] = [
	[Color(1.0, 0.36, 0.62), Color(1.0, 0.62, 0.20), Color(0.07, 0.05, 0.10), Color(0.96, 0.94, 0.88)],
	[Color(0.20, 0.90, 0.95), Color(0.62, 1.0, 0.25), Color(0.05, 0.08, 0.12), Color(0.95, 0.96, 0.90)],
	[Color(1.0, 0.86, 0.15), Color(0.95, 0.22, 0.20), Color(0.10, 0.05, 0.06), Color(0.98, 0.95, 0.86)],
	[Color(0.70, 0.40, 1.0), Color(0.25, 0.45, 1.0), Color(0.06, 0.05, 0.12), Color(0.92, 0.95, 1.0)],
	[Color(0.45, 1.0, 0.70), Color(0.10, 0.62, 0.55), Color(0.04, 0.08, 0.08), Color(0.98, 0.92, 0.70)],
]
const GRAFFITI_TAG_COLORS: Array[Color] = [Color(0.92, 0.92, 0.86), Color(0.30, 0.90, 1.0)]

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
const NEON_WORDS: Array[String] = [
	"AO VIVO", "ÍNDICE", "CONFIE", "REPRISE", "BIS", "FLÍPER", "JORNAL", "CORTA!",
	"NO AR", "FAMA", "AUDIÊNCIA",
]
# [nome, emblema, cor de cima, cor de baixo]
const HEROES: Array[Array] = [
	["VÉRTICE", "triangle", Color(0.15, 0.85, 0.95), Color(0.05, 0.25, 0.55)],
	["DAMA ÍON", "diamond", Color(0.72, 0.45, 1.0), Color(0.22, 0.08, 0.45)],
	["COLOSSO", "block", Color(1.0, 0.62, 0.18), Color(0.55, 0.16, 0.05)],
	["FAROL", "disc", Color(1.0, 0.90, 0.30), Color(0.60, 0.36, 0.05)],
	["TROVOADA", "bolt", Color(0.45, 0.62, 1.0), Color(0.08, 0.10, 0.38)],
	["SENHORITA ZERO", "ring", Color(1.0, 0.50, 0.72), Color(0.45, 0.06, 0.28)],
]
# Prédios nos cantos: [x0, x1, z0, z1, altura]. Os eixos são dos bairros.
const CORNER_LOTS: Array[Array] = [
	[-62, -47, -62, -32, 38], [-47, -32, -62, -32, 28],
	[33, 48, -62, -32, 36], [48, 62, -62, -32, 46],
	[-62, -47, 32, 62, 31], [-47, -32, 32, 62, 26],
	[33, 48, 32, 62, 28], [48, 62, 32, 62, 39],
]
# Posições locais do mobiliário existente na praça, de norte a leste.
const PLAZA_PROPS: Array[Array] = [
	["lamp", "", "lamp", "totem", "", "vending", "lamp", "bench", "lamp"],
	["lamp", "", "lamp", "vending", "", "bench", "lamp", "bench", "lamp"],
	["", "", "lamp", "bench", "lamp", "kiosk", "", "totem", "lamp"],
	["lamp", "van", "lamp", "bench", "lamp", "totem", "lamp", "", ""],
]
const PAPER := Color(0.91, 0.82, 0.64)
const INK := Color(0.15, 0.12, 0.13)
const HEADLINE := Color(0.76, 0.13, 0.18)
const WOOD := Color(0.55, 0.35, 0.21)
const CANVAS := Color(0.72, 0.66, 0.49)
const CONCRETE := Color(0.66, 0.69, 0.73)
const SIGNAL_RED := Color(1.0, 0.13, 0.18)
const GALLERY_LENGTH: float = BLOCK_END - PLAZA
const GALLERY_HALF_WIDTH: float = 6.4
const GALLERY_ACCENTS: Array[Color] = [
	Color(0.08, 0.90, 1.0), Color(1.0, 0.14, 0.69), PAINT_YELLOW,
]
const GALLERY_SIGNS: Array[Array] = [
	["FLIPERAMA NÍVEL 99", "VITRINE BIS", "REPRISE ELÉTRICA"],
	["LUZ DE CENA", "VISÃO ALÉM", "COR & QUADRO"],
]
const BACKLOT_FRONTS: Array[Array] = [
	[Vector3(-26.5, 0, 39), PI * 0.5], [Vector3(-26.5, 0, 51), PI * 0.5],
	[Vector3(-15, 0, 58.5), PI], [Vector3(-9, 0, 38), PI],
	[Vector3(27, 0, 39), -PI * 0.5], [Vector3(27, 0, 50), -PI * 0.5],
	[Vector3(23, 0, 59), PI],
]
const EQUIPMENT_SPOTS: Array[Vector3] = [
	Vector3(24, 0, 33.5), Vector3(24, 0, 45), Vector3(26, 0, 56),
	Vector3(-6.5, 0, 47), Vector3(-6.5, 0, 58), Vector3(-27, 0, 33.5),
	Vector3(-27, 0, 58.5), Vector3(-12, 0, 33.5),
]
const ARCADE_TITLES: Array[String] = ["DOBRA", "SALTO", "BIS"]
const SET_TITLES: Array[String] = ["EDIÇÃO DA NOITE", "EM CENA", "FAMA EM CARTAZ"]
const DISH_SEGMENTS: int = 24
const DISH_RINGS: int = 5


var _rng := RandomNumberGenerator.new()
# Sorteio próprio do relevo das fachadas, para não mudar o resto da cidade.
var _relief_rng := RandomNumberGenerator.new()
# Sorteio próprio do grafite e dos rasgos: um sorteio a mais no `_rng` mudaria o resto da cidade.
var _graffiti_rng := RandomNumberGenerator.new()
var _pickup_script: Script = load("res://scripts/world/pickup_prop.gd")
var _pickups: int = 0
var _toon: Shader = load("res://shaders/toon.gdshader")
var _building_shader: Shader = load("res://shaders/building.gdshader")
var _painted_shader: Shader = load("res://shaders/painted_surface.gdshader")
var _screen_shader: Shader = load("res://shaders/screen.gdshader")
var _torn_shader: Shader = load("res://shaders/torn_poster.gdshader")
var _graffiti_shader: Shader = load("res://shaders/graffiti.gdshader")
var _font: Font = ThemeDB.fallback_font
var _box := BoxMesh.new()
var _quad := QuadMesh.new()
var _cylinder := CylinderMesh.new()
var _prism := PrismMesh.new()
var _sphere := SphereMesh.new()
var _torus := TorusMesh.new()
var _materials: Dictionary = {}
var _shop_index: int = 0
var _poster_index: int = 0
var _hero_index: int = 0
var _word_index: int = 0
var _lights: int = 0


func _initialize() -> void:
	_rng.seed = 20261127
	_relief_rng.seed = 20261206
	_graffiti_rng.seed = 20261207
	_cylinder.radial_segments = 24
	_cylinder.rings = 1
	_sphere.radial_segments = 24
	_sphere.rings = 12
	_torus.inner_radius = 0.72
	_torus.outer_radius = 1.0

	var root := Node3D.new()
	root.name = "HeroCity"
	_build_ground(_group(root, "Ground"))
	_build_blocks(_group(root, "Blocks"))
	var sides: Array[Node3D] = [
		_group(root, "PlazaNorth", Vector3(0, 0, -PLAZA), 0.0),
		_group(root, "PlazaSouth", Vector3(0, 0, PLAZA), PI),
		_group(root, "PlazaWest", Vector3(-PLAZA, 0, 0), PI * 0.5),
		_group(root, "PlazaEast", Vector3(PLAZA, 0, 0), -PI * 0.5),
	]
	for index: int in sides.size():
		_build_screens(_group(sides[index], "Screens"), index)
		_build_props(_group(sides[index], "Props"), index)
	var districts := _group(root, "Districts")
	_build_news_street(_group(districts, "RuaDasBancas", Vector3(-46, 0, 0)))
	_build_gallery(_group(districts, "GaleriaLuminosa", Vector3(PLAZA, 0, 19.5)))
	_build_backlot(_group(districts, "OsFundos"))
	_build_signal_district(_group(districts, "TorreDoSinal"))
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
		print("OK | %s gravada (%d bairros, %d luzes, %d pegáveis)" % [OUT, districts.get_child_count(), _lights, _pickups])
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


# Superfície pintada no shader (asfalto, piso, pintura gasta, concreto): ver painted_surface.gdshader.
func _surface(kind: int, color: Color, params: Dictionary = {}) -> ShaderMaterial:
	var key := "surface:%d:%s:%s" % [kind, color.to_html(), var_to_str(params)]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = _painted_shader
		material.set_shader_parameter(&"albedo", color)
		material.set_shader_parameter(&"surface", kind)
		for param: StringName in params:
			material.set_shader_parameter(param, params[param])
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


# Quad de grafite ou rasgo: na frente da peça, sem sombra (é tinta e papel, não volume).
func _decal(parent: Node, node_name: String, at: Vector3, size: Vector2, material: Material,
		rot := Vector3.ZERO) -> MeshInstance3D:
	var node := _mesh(parent, _quad, node_name, at, Vector3(size.x, size.y, 1.0), material, rot)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _tear_material() -> ShaderMaterial:
	if not _materials.has("tear"):
		var material := ShaderMaterial.new()
		material.shader = _torn_shader
		_materials["tear"] = material
	return _materials["tear"]


# Grafite: peça (letras de bolha) ou tag (traço fino), com paleta sorteada.
func _graffiti(parent: Node, at: Vector3, size: Vector2, piece: bool, rot := Vector3.ZERO) -> MeshInstance3D:
	var palette := _graffiti_rng.randi() % (GRAFFITI_PALETTES.size() if piece else GRAFFITI_TAG_COLORS.size())
	var key := "graffiti:%s:%d" % [piece, palette]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = _graffiti_shader
		material.set_shader_parameter(&"kind", 0 if piece else 1)
		if piece:
			var colors: Array = GRAFFITI_PALETTES[palette]
			material.set_shader_parameter(&"fill_a", colors[0])
			material.set_shader_parameter(&"fill_b", colors[1])
			material.set_shader_parameter(&"outline_color", colors[2])
			material.set_shader_parameter(&"halo_color", colors[3])
		else:
			material.set_shader_parameter(&"fill_a", GRAFFITI_TAG_COLORS[palette])
		_materials[key] = material
	return _decal(parent, "Graffiti", at, size, _materials[key], rot)


func _building_material(color: Color, lit_ratio: float, cell: Vector2, base: float = 6.8) -> ShaderMaterial:
	var key := "building:%s:%.2f:%s:%.1f" % [color.to_html(), lit_ratio, cell, base]
	if not _materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = _building_shader
		material.set_shader_parameter(&"albedo", color)
		material.set_shader_parameter(&"glass_color", color.darkened(0.6).lerp(Color(0.05, 0.08, 0.2), 0.4))
		material.set_shader_parameter(&"lit_ratio", lit_ratio)
		material.set_shader_parameter(&"window_cell", cell)
		material.set_shader_parameter(&"window_fill", WINDOW_FILL)
		material.set_shader_parameter(&"edge_margin", WINDOW_EDGE_MARGIN)
		material.set_shader_parameter(&"top_margin", WINDOW_TOP_MARGIN)
		material.set_shader_parameter(&"base_height", base)
		_materials[key] = material
	return _materials[key]


# Colunas (x) e linhas (y) da grade de janelas numa face, como no building.gdshader:
# colunas inteiras centradas na face e linhas de `base` até `top − WINDOW_TOP_MARGIN`.
# A folga de 0,001 evita que o shader (float32) e o gerador discordem numa divisão exata.
func _window_grid(length: float, top: float, base: float, cell: Vector2) -> Vector2i:
	var columns := maxi(0, floori((length - 2.0 * WINDOW_EDGE_MARGIN) / cell.x + 0.001))
	var rows := maxi(0, floori((top - WINDOW_TOP_MARGIN - base) / cell.y + 0.001))
	return Vector2i(columns, rows)


# Ar-condicionado e varandas em relevo, alinhados à grade de janelas. `center` e `size`:
# caixa do prédio nas coordenadas de `parent`; `normals`: faces que recebem relevo.
# Começa na segunda linha da grade, acima dos letreiros e canos das lojas.
# `keep_center_clear`: deixa livres as colunas a menos de uma célula do meio (letreiro
# vertical na frente): a do meio, se forem ímpares; as duas centrais, se forem pares.
# `max_x`: nada além de |x| = max_x no espaço de `parent` (atrás da fileira vizinha).
func _facade_relief(parent: Node3D, units: Array[Transform3D], center: Vector3, size: Vector3,
		normals: Array[Vector3], base: float, cell: Vector2, color: Color,
		keep_center_clear := false, max_x := INF) -> void:
	var top := center.y + size.y * 0.5
	var half_window := WINDOW_FILL.x * cell.x * 0.5
	var balcony_column := _relief_rng.randi() % 2 if _relief_rng.randf() < BALCONY_CHANCE else -1
	var balconies: Array[Transform3D] = []
	for normal: Vector3 in normals:
		var tangent := Vector3.UP.cross(normal)
		var x_face := absf(normal.x) > 0.5
		var length := size.z if x_face else size.x
		var wall := center + normal * (size.x if x_face else size.z) * 0.5
		var grid := _window_grid(length, top, base, cell)
		for row: int in range(1, grid.y):
			var floor_at := Vector3(wall.x, base + row * cell.y, wall.z)
			for column: int in grid.x:
				var along := (column + 0.5 - grid.x * 0.5) * cell.x
				if keep_center_clear and absf(along) < cell.x - 0.01:
					continue
				var at := floor_at + tangent * along
				if absf(at.x) + cell.x * 0.5 > max_x:
					continue
				if balcony_column >= 0 and column % 2 == balcony_column:
					_add_balcony(balconies, at, tangent, normal, cell.x * 0.85)
				elif _relief_rng.randf() < AC_CHANCE:
					var side := 1.0 if _relief_rng.randf() < 0.5 else -1.0
					var spot := at + tangent * side * (half_window - 0.3) + Vector3.UP * 0.335 + normal * 0.25
					units.append(Transform3D(Basis(tangent * 0.9, Vector3.UP * 0.55, normal * 0.5), spot))
	_multimesh(parent, "Balconies", balconies, _surface(SURFACE_CONCRETE, color.lightened(0.12)))


# Varanda: laje no nível do andar e peitoril maciço na frente e nos lados.
# A base (tangente, cima, normal) é destra, para a caixa não sair do avesso.
func _add_balcony(parts: Array[Transform3D], at: Vector3, tangent: Vector3, normal: Vector3, width: float) -> void:
	const DEPTH := 0.9
	const RAIL := 0.95
	const THICK := 0.08
	parts.append(Transform3D(Basis(tangent * width, Vector3.UP * 0.14, normal * DEPTH),
			at + normal * DEPTH * 0.5 + Vector3.DOWN * 0.07))
	var rail_up := Vector3.UP * RAIL * 0.5
	parts.append(Transform3D(Basis(tangent * width, Vector3.UP * RAIL, normal * THICK),
			at + normal * (DEPTH - THICK * 0.5) + rail_up))
	for side: float in [-1.0, 1.0]:
		parts.append(Transform3D(Basis(tangent * THICK, Vector3.UP * RAIL, normal * (DEPTH - THICK)),
				at + tangent * side * (width - THICK) * 0.5 + normal * (DEPTH - THICK) * 0.5 + rail_up))


# Muitas caixas iguais num nó só (uma chamada de desenho), nas coordenadas de `parent`.
# O buffer é montado à mão: no modo headless, `set_instance_transform` não guarda nada
# (o servidor de render é de mentira) e a cena sairia sem as instâncias.
# Formato: por instância, as 3 linhas da base com a origem no fim de cada uma.
func _multimesh(parent: Node, node_name: String, transforms: Array[Transform3D], material: Material) -> void:
	if transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _box
	multimesh.instance_count = transforms.size()
	var buffer := PackedFloat32Array()
	for transform: Transform3D in transforms:
		var basis := transform.basis
		buffer.append_array([
			basis.x.x, basis.y.x, basis.z.x, transform.origin.x,
			basis.x.y, basis.y.y, basis.z.y, transform.origin.y,
			basis.x.z, basis.y.z, basis.z.z, transform.origin.z,
		])
	multimesh.buffer = buffer
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	node.material_override = material
	parent.add_child(node, true)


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
		solid: bool = false, rot := Vector3.ZERO, unlit: bool = false,
		material: Material = null) -> MeshInstance3D:
	var node := _mesh(parent, _box, node_name, at, size, material if material else _paint(color, unlit), rot)
	if solid:
		_solid(parent, node_name, at, size, rot)
	return node


func _beam(parent: Node3D, node_name: String, start: Vector3, end: Vector3,
		width: float, color: Color, solid: bool = false) -> void:
	var span := end - start
	var turn := Quaternion(Vector3.UP, span.normalized()).get_euler()
	_block(parent, node_name, (start + end) * 0.5, Vector3(width, span.length(), width), color, solid)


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
		letters.append(word[index].strip_edges())
	return "\n".join(letters)


func _next_word() -> String:
	_word_index += 1
	return NEON_WORDS[(_word_index * 7) % NEON_WORDS.size()]


func _light(parent: Node, at: Vector3, color: Color, reach: float = 9.0, energy: float = 1.3) -> void:
	if _lights >= 32:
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

func _in_any_lot(point: Vector3) -> bool:
	for lot: Array in CORNER_LOTS:
		if point.x > lot[0] and point.x < lot[1] and point.z > lot[2] and point.z < lot[3]:
			return true
	return false


# --- chão ---------------------------------------------------------------------

func _build_ground(ground: Node3D) -> void:
	# Chão fora da praça (a praça é o Floor de main.tscn): quatro lajes com colisão.
	var span := CITY - PLAZA
	# Remendos mais claros no asfalto; as manchas largas e o granulado vêm mais fortes que o padrão.
	var asphalt := _surface(SURFACE_ASPHALT, ASPHALT, {&"spot_color": ASPHALT.lightened(0.12),
			&"spot_amount": 0.3, &"spot_scale": 5.0, &"stain_strength": 0.35, &"mottle_strength": 0.18,
			&"grain_strength": 0.14})
	var paint_white := _surface(SURFACE_PAINT, PAINT_WHITE, {&"under_color": ASPHALT, &"spot_amount": 0.0,
			&"wear_amount": 0.22, &"wear_scale": 1.4})
	var paint_yellow := _surface(SURFACE_PAINT, PAINT_YELLOW, {&"under_color": ASPHALT, &"spot_amount": 0.0,
			&"wear_amount": 0.22, &"wear_scale": 1.4})
	var sidewalk := _surface(SURFACE_PAVING, SIDEWALK,
			{&"tile_size": Vector2(0.8, 0.8), &"curb_width": 0.22, &"curb_color": CURB})
	_block(ground, "GroundNorth", Vector3(0, -0.5, -(PLAZA + span * 0.5)), Vector3(CITY * 2.0, 1.0, span), ASPHALT, true, Vector3.ZERO, false, asphalt)
	_block(ground, "GroundSouth", Vector3(0, -0.5, PLAZA + span * 0.5), Vector3(CITY * 2.0, 1.0, span), ASPHALT, true, Vector3.ZERO, false, asphalt)
	_block(ground, "GroundWest", Vector3(-(PLAZA + span * 0.5), -0.5, 0), Vector3(span, 1.0, PLAZA * 2.0), ASPHALT, true, Vector3.ZERO, false, asphalt)
	_block(ground, "GroundEast", Vector3(PLAZA + span * 0.5, -0.5, 0), Vector3(span, 1.0, PLAZA * 2.0), ASPHALT, true, Vector3.ZERO, false, asphalt)

	# Calçada da praça, interrompida nas bocas das avenidas.
	for sign: float in [-1.0, 1.0]:
		for part: float in [-1.0, 1.0]:
			# Termina em |x| = 26,8: as quinas ficam só com as calçadas em z, sem duas peças no mesmo plano.
			_block(ground, "Sidewalk", Vector3(part * 15.9, 0.012, sign * 28.4), Vector3(21.8, 0.02, 3.2), SIDEWALK, false, Vector3.ZERO, false, sidewalk)
		_block(ground, "Sidewalk", Vector3(sign * 28.4, 0.012, -8.65), Vector3(3.2, 0.02, 42.7), SIDEWALK, false, Vector3.ZERO, false, sidewalk)
		_block(ground, "Sidewalk", Vector3(sign * 28.4, 0.012, 28.25), Vector3(3.2, 0.02, 3.5), SIDEWALK, false, Vector3.ZERO, false, sidewalk)
	# Juntas do piso da praça.
	for index: int in 14:
		_block(ground, "Joint", Vector3(-26.0 + index * 4.0, 0.008, -7.0), Vector3(0.07, 0.012, 38.8), PLAZA_LINE)
	for index: int in 10:
		_block(ground, "Joint", Vector3(0, 0.008, -26.0 + index * 4.0), Vector3(52.8, 0.012, 0.07), PLAZA_LINE)

	# Avenida leste-oeste: atravessa a praça (corredor em z = 20) e a cidade.
	_block(ground, "Avenue", Vector3(0, 0.01, 19.5), Vector3(PLAZA * 2.0, 0.016, 13.0), ASPHALT, false, Vector3.ZERO, false, asphalt)
	for z: float in [13.2, 25.8]:
		_block(ground, "AvenueEdge", Vector3(0, 0.022, z), Vector3(CITY * 2.0, 0.01, 0.16), PAINT_WHITE, false, Vector3.ZERO, false, paint_white)
	for index: int in 34:
		var x := -66.0 + index * 4.0
		_block(ground, "LaneDash", Vector3(x, 0.022, 17.6), Vector3(2.4, 0.01, 0.18), PAINT_YELLOW, false, Vector3.ZERO, false, paint_yellow)
		_block(ground, "LaneDash", Vector3(x, 0.022, 22.4), Vector3(2.4, 0.01, 0.18), PAINT_YELLOW, false, Vector3.ZERO, false, paint_yellow)
	for side: float in [-1.0, 1.0]:
		for index: int in 12:
			_block(ground, "Crosswalk", Vector3(side * 27.6, 0.022, 14.0 + index), Vector3(3.2, 0.01, 0.5), PAINT_WHITE, false, Vector3.ZERO, false, paint_white)
		# Avenidas norte e sul.
		for index: int in 8:
			_block(ground, "LaneDash", Vector3(0, 0.022, side * (33.0 + index * 4.0)), Vector3(0.18, 0.01, 2.4), PAINT_YELLOW, false, Vector3.ZERO, false, paint_yellow)
		for index: int in 9:
			_block(ground, "Crosswalk", Vector3(-4.0 + index, 0.022, side * 32.0), Vector3(0.5, 0.01, 3.0), PAINT_WHITE, false, Vector3.ZERO, false, paint_white)
		# Anel externo.
		for index: int in 17:
			var along := -64.0 + index * 8.0
			_block(ground, "RingDash", Vector3(along, 0.022, side * 66.0), Vector3(3.0, 0.01, 0.18), PAINT_YELLOW, false, Vector3.ZERO, false, paint_yellow)
			_block(ground, "RingDash", Vector3(side * 66.0, 0.022, along), Vector3(0.18, 0.01, 3.0), PAINT_YELLOW, false, Vector3.ZERO, false, paint_yellow)
	_text(ground, "ZONA DE HERÓIS", Vector3(-9.0, 0.03, 15.3), Vector2(9.0, 1.3), PAINT_YELLOW, Vector3(-PI * 0.5, 0, 0))
	_text(ground, "DEVAGAR • FÃS NA PISTA", Vector3(9.0, 0.03, 24.4), Vector2(11.0, 1.1), PAINT_WHITE, Vector3(-PI * 0.5, 0, 0))
	_text(ground, "PARE", Vector3(0.0, 0.03, -36.5), Vector2(4.0, 1.6), PAINT_WHITE, Vector3(-PI * 0.5, 0, 0))
	_text(ground, "PARE", Vector3(0.0, 0.03, 36.5), Vector2(4.0, 1.6), PAINT_WHITE, Vector3(-PI * 0.5, PI, 0))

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
	var units: Array[Transform3D] = []
	for lot: Array in CORNER_LOTS:
		var x0: float = lot[0]
		var x1: float = lot[1]
		var z0: float = lot[2]
		var z1: float = lot[3]
		var height: float = lot[4]
		var center := Vector3((x0 + x1) * 0.5, height * 0.5, (z0 + z1) * 0.5)
		var size := Vector3(x1 - x0, height, z1 - z0)
		var color := BUILDING_COLORS[_rng.randi() % BUILDING_COLORS.size()]
		var building := _group(blocks, "Lot")
		var base := minf(6.8, height)
		_mesh(building, _box, "Building", center, size,
				_building_material(color, 0.26 + 0.08 * (_rng.randi() % 4), BLOCK_WINDOW_CELL, base))
		_solid(building, "Building", center, size)
		_build_roof(building, lot, color)
		var faces: Array[Array] = [
			[Vector3(center.x, 0, z1), 0.0, size.x],
			[Vector3(center.x, 0, z0), PI, size.x],
			[Vector3(x1, 0, center.z), PI * 0.5, size.z],
			[Vector3(x0, 0, center.z), -PI * 0.5, size.z],
		]
		var street_faces: Array[Vector3] = []
		for face: Array in faces:
			_build_face(building, face[0], face[1], face[2])
			var outward := Vector3.BACK.rotated(Vector3.UP, face[1]).round()
			if not _in_any_lot(face[0] + outward):
				street_faces.append(outward)
		_facade_relief(building, units, center, size, street_faces, base, BLOCK_WINDOW_CELL, color)
	# Os lotes ficam na origem de Blocks: o relevo, calculado no espaço do lote, vale aqui.
	_multimesh(blocks, "AirConditioners", units, _paint(AC_COLOR))


func _build_roof(building: Node3D, lot: Array, color: Color) -> void:
	var height: float = lot[4]
	var center := Vector3((lot[0] + lot[1]) * 0.5, height, (lot[2] + lot[3]) * 0.5)
	var size := Vector2(lot[1] - lot[0], lot[3] - lot[2])
	# Mureta do telhado: borda de 0,3 m em volta da laje (pintada no building.gdshader),
	# saindo 0,15 m para fora da fachada, como a laje inteira que havia antes. É sólida:
	# o herói não atravessa a beirada, pula por cima.
	var parapet := _surface(SURFACE_CONCRETE, color.darkened(0.35),
			{&"spot_color": color.darkened(0.35).darkened(0.25), &"spot_amount": 0.15, &"streak_strength": 0.14})
	var rim_y := center + Vector3(0, 0.25, 0)
	var outer := Vector2(size.x + 0.3, size.y + 0.3)
	for side: float in [-1.0, 1.0]:
		_block(building, "Parapet", rim_y + Vector3(0, 0, side * (outer.y - 0.3) * 0.5),
				Vector3(outer.x, 0.6, 0.3), Color.BLACK, true, Vector3.ZERO, false, parapet)
		_block(building, "Parapet", rim_y + Vector3(side * (outer.x - 0.3) * 0.5, 0, 0),
				Vector3(0.3, 0.6, outer.y - 0.6), Color.BLACK, true, Vector3.ZERO, false, parapet)
	match _rng.randi() % 4:
		0:
			_mesh(building, _cylinder, "WaterTank", center + Vector3(size.x * 0.2, 1.6, 0), Vector3(1.6, 2.6, 1.6), _paint(Color(0.30, 0.26, 0.24)))
		1:
			_block(building, "Antenna", center + Vector3(size.x * 0.2, 3.5, size.y * 0.2), Vector3(0.14, 7.0, 0.14), METAL)
			_block(building, "Beacon", center + Vector3(size.x * 0.2, 7.2, size.y * 0.2), Vector3(0.3, 0.3, 0.3), Color(1.0, 0.15, 0.2), false, Vector3.ZERO, true)
		2:
			var house := Vector3(size.x * 0.4, 2.6, size.y * 0.4)
			var house_at := center + Vector3(0, 1.3, 0)
			_block(building, "RoofHouse", house_at, house, Color.BLACK,
					false, Vector3.ZERO, false, _surface(SURFACE_CONCRETE, color.darkened(0.25),
					{&"spot_color": color.darkened(0.25).darkened(0.25), &"spot_amount": 0.15, &"streak_strength": 0.14}))
			# Grafite numa face sorteada, com a base 0,5 m acima da laje.
			var face := _graffiti_rng.randi() % 4
			var turn := face * PI * 0.5
			var normal := Vector3.BACK.rotated(Vector3.UP, turn)
			var face_width := house.x if face % 2 == 0 else house.z
			var face_depth := house.z if face % 2 == 0 else house.x
			_graffiti(building, house_at + normal * (face_depth * 0.5 + 0.015),
					Vector2(minf(face_width - 1.0, 4.0), 1.6), true, Vector3(0, turn, 0))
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
func _build_face(building: Node3D, origin: Vector3, rot_y: float, length: float) -> void:
	var outward := Vector3.BACK.rotated(Vector3.UP, rot_y)
	if _in_any_lot(origin + outward):
		return
	var frame := _group(building, "Face", origin, rot_y)
	var count := maxi(1, roundi(length / SLOT))
	var width := length / count
	for index: int in count:
		var local_x := -length * 0.5 + width * (index + 0.5)
		var slot := _group(frame, "Slot", Vector3(local_x, 0, 0))
		if width < 5.0 or index % 3 == 0:
			_build_back(slot, width)
		elif index % 3 == 1:
			_build_shop(slot)
		else:
			_build_posters(slot)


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
	# Grafite entre a porta e o cano, abaixo do ar-condicionado.
	var left := -half * 0.5 + 0.65
	var right := half - 0.21
	if right - left >= 1.2 and _graffiti_rng.randf() < GRAFFITI_BACK_CHANCE:
		var piece := _graffiti_rng.randf() < GRAFFITI_PIECE_RATIO
		_graffiti(slot, Vector3((left + right) * 0.5, 1.575, 0.015),
				Vector2(minf(right - left, 2.4), 1.5 if piece else 1.1), piece)


# --- pisos e entradas dos bairros --------------------------------------------

func _build_district_gate(parent: Node3D, at: Vector3, turn: float, title: String,
		letter_color: Color, board_color: Color) -> void:
	var gate := _group(parent, "DistrictGate", at, turn)
	_block(gate, "Header", Vector3(0, 6.7, 0), Vector3(12.0, 1.4, 0.32), board_color)
	_text(gate, title, Vector3(0, 6.7, 0.18), Vector2(11.2, 0.94), letter_color)
	_block(gate, "LightStrip", Vector3(0, 5.99, 0.04), Vector3(11.4, 0.06, 0.35),
			letter_color, false, Vector3.ZERO, true)
	for side: float in [-1.0, 1.0]:
		_block(gate, "GatePost", Vector3(side * 5.8, 3.2, 0), Vector3(0.24, 6.4, 0.24), METAL, true)


func _build_news_floor(street: Node3D) -> void:
	var floor_group := _group(street, "CreamStoneFloor")
	# Revestimentos visuais sobre o chão original, sem novas colisões.
	# Placas alinhadas às juntas de geometria (x = -62 + 4i e z = -28 + 3,7i, em coordenadas de mundo).
	var stone := _surface(SURFACE_PAVING, PAPER, {&"tile_size": Vector2(4.0, 3.7),
			&"tile_offset": Vector2(-62.0, -28.0), &"joint_width": 0.0, &"spot_color": PAPER.darkened(0.2),
			&"spot_amount": 0.15})
	_block(floor_group, "Stone", Vector3(0, 0.035, 0), Vector3(32, 0.02, 60), PAPER, false, Vector3.ZERO, false, stone)
	for index: int in 16:
		var z := -28.0 + index * 3.7
		_block(floor_group, "PavingJoint", Vector3(0, 0.049, z), Vector3(32, 0.008, 0.045), PAPER.darkened(0.29))
	for index: int in 9:
		_block(floor_group, "PavingJoint", Vector3(-16 + index * 4.0, 0.05, 0),
				Vector3(0.045, 0.008, 60), PAPER.darkened(0.29))
	for x: float in [-11.2, -1.4, 1.4, 11.2]:
		_block(floor_group, "PromenadeBand", Vector3(x, 0.056, 0), Vector3(0.24, 0.009, 60), HEADLINE)
	for z: float in [14.7, 24.3]:
		_block(floor_group, "AvenueBand", Vector3(0, 0.057, z), Vector3(32, 0.009, 0.24), INK)


func _build_gallery_floor(gallery: Node3D) -> void:
	var floor_group := _group(gallery, "GlossyTileFloor", Vector3(GALLERY_LENGTH * 0.5, 0, -19.5))
	var tile := StandardMaterial3D.new()
	tile.albedo_color = Color(0.20, 0.24, 0.31)
	tile.metallic = 0.55
	tile.roughness = 0.18
	tile.emission_enabled = true
	tile.emission = Color(0.035, 0.055, 0.085)
	_mesh(floor_group, _box, "Tiles", Vector3(0, 0.035, 0), Vector3(32, 0.02, 60), tile)
	for index: int in 17:
		_block(floor_group, "TileJoint", Vector3(-16 + index * 2.0, 0.049, 0),
				Vector3(0.045, 0.007, 60), STEEL.darkened(0.25))
	for index: int in 31:
		_block(floor_group, "TileJoint", Vector3(0, 0.05, -30 + index * 2.0),
				Vector3(32, 0.007, 0.045), STEEL.darkened(0.25))
	for index: int in 5:
		var color := GALLERY_ACCENTS[index % 2]
		var z := -26.0 + index * 12.0
		_block(floor_group, "NeonInlay", Vector3(0, 0.056, z), Vector3(32, 0.008, 0.12),
				color, false, Vector3.ZERO, true)
	for side: float in [-1.0, 1.0]:
		_block(floor_group, "NeonBorder", Vector3(side * 14.0, 0.056, 0), Vector3(0.12, 0.008, 60),
				GALLERY_ACCENTS[0 if side < 0.0 else 1], false, Vector3.ZERO, true)


func _build_backlot_floor(backlot: Node3D) -> void:
	var floor_group := _group(backlot, "ProductionFloor", Vector3(0, 0, 46))
	_block(floor_group, "PlywoodBase", Vector3(0, 0.035, 0), Vector3(60, 0.02, 32), WOOD.lightened(0.27))
	for row: int in 8:
		var z := -14.0 + row * 4.0
		for column: int in 6:
			var x := -25.0 + column * 10.0
			var color := CANVAS if (row + column) % 3 == 0 else WOOD.lightened(0.19 + 0.04 * (column % 2))
			_block(floor_group, "Sheet", Vector3(x, 0.049, z), Vector3(9.92, 0.008, 3.92), color)
			_block(floor_group, "SheetSeam", Vector3(x - 4.4, 0.056, z), Vector3(0.035, 0.006, 3.8), WOOD.darkened(0.18))
	for side: float in [-1.0, 1.0]:
		for index: int in 16:
			var color := PAINT_YELLOW if index % 2 == 0 else INK
			_block(floor_group, "HazardTape", Vector3(side * 4.7, 0.065, -15 + index * 2),
					Vector3(0.40, 0.012, 1.90), color)
		for index: int in 3:
			var mark := _group(floor_group, "SceneMark", Vector3(side * 10, 0.07, -11 + index * 10))
			_block(mark, "Cross", Vector3.ZERO, Vector3(1.6, 0.008, 0.13), PAINT_YELLOW)
			_block(mark, "Cross", Vector3.ZERO, Vector3(0.13, 0.008, 1.6), PAINT_YELLOW)
			_text(mark, "TOMADA %02d" % (1 + index + (3 if side > 0 else 0)), Vector3(0, 0.015, 1.25),
					Vector2(4.4, 0.72), INK, Vector3(-PI * 0.5, 0, 0))
			_block(mark, "ArrowShaft", Vector3(side * 3.0, 0, 0), Vector3(1.8, 0.01, 0.15), PAINT_YELLOW)
			for turn: float in [-PI * 0.25, PI * 0.25]:
				_block(mark, "ArrowHead", Vector3(side * 3.65, 0, 0),
						Vector3(0.75, 0.01, 0.15), PAINT_YELLOW, false, Vector3(0, turn, 0))


func _build_signal_floor(district: Node3D) -> void:
	var floor_group := _group(district, "SignalConcreteFloor", Vector3(0, 0, -46))
	_block(floor_group, "Concrete", Vector3(0, 0.035, 0), Vector3(60, 0.02, 32), CONCRETE,
			false, Vector3.ZERO, false, _surface(SURFACE_CONCRETE, CONCRETE, {&"spot_color": CONCRETE.darkened(0.25), &"spot_amount": 0.15}))
	for index: int in 13:
		_block(floor_group, "ExpansionJoint", Vector3(-30 + index * 5.0, 0.05, 0),
				Vector3(0.05, 0.008, 32), CONCRETE.darkened(0.25))
	for z: float in [-16.0, -8.0, 0.0, 8.0, 16.0]:
		_block(floor_group, "ExpansionJoint", Vector3(0, 0.05, z), Vector3(60, 0.008, 0.05), CONCRETE.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		_block(floor_group, "RedBorder", Vector3(side * 28, 0.057, 0), Vector3(0.4, 0.01, 32), SIGNAL_RED)
		for index: int in 8:
			_block(floor_group, "SignalLane", Vector3(side * 4.8, 0.057, -14.0 + index * 4),
					Vector3(0.22, 0.01, 2.2), SIGNAL_RED)



# --- oeste: Rua das Bancas ----------------------------------------------------

func _build_news_street(street: Node3D) -> void:
	_build_news_floor(street)
	for side: float in [-1.0, 1.0]:
		var turn := -side * PI * 0.5
		for index: int in 3:
			var wall := _group(street, "PosterWall", Vector3(side * 13.8, 0, -23.5 + index * 13.0), turn)
			_build_poster_wall(wall, index * 2 + (0 if side < 0.0 else 1))
		for z: float in [-18.5, 1.5]:
			_build_newsstand(_group(street, "Newsstand", Vector3(side * 10.2, 0, z), turn))
		for z: float in [-8.5, 10.0]:
			_build_poster_column(street, Vector3(side * 8.7, 0, z))
		for z: float in [-25.0, 27.0]:
			var lamp_at := Vector3(side * 1.5, 0, z)
			_build_lamp(street, lamp_at)
			_light(street, lamp_at + Vector3(0, 5.7, 1.4), WARM_LIGHT, 14.0, 1.8)
		var rear_wall := _group(street, "PosterWall", Vector3(side * 8.5, 0, 28.6), PI)
		_build_poster_wall(rear_wall, 6)
	_build_district_gate(street, Vector3(15.2, 0, 19.5), PI * 0.5, "RUA DAS BANCAS", PAPER, HEADLINE)


func _build_poster_wall(wall: Node3D, issue: int) -> void:
	# Uma caixa lisa atende ao Modo Desenho e ao Exílio. Os cartazes são visuais.
	_block(wall, "Wall", Vector3(0, 1.8, 0), Vector3(11.8, 3.6, 0.42), INK, true, Vector3.ZERO, false,
			_surface(SURFACE_CONCRETE, INK.lightened(0.08), {&"spot_color": INK.darkened(0.3), &"spot_amount": 0.2, &"streak_strength": 0.12}))
	_block(wall, "Coping", Vector3(0, 3.56, 0), Vector3(12.0, 0.16, 0.53), PAPER, false, Vector3.ZERO, false,
			_surface(SURFACE_CONCRETE, PAPER.darkened(0.12), {&"spot_color": PAPER.darkened(0.35), &"spot_amount": 0.12}))
	for row: int in 2:
		for column: int in 5:
			var x := (float(column) - 2.0) * 2.25
			var y := 1.02 + row * 1.62
			var index := issue + column + row * 5
			_build_print(wall, Vector3(x, y, 0.22), Vector2(2.12, 1.49), index, TEAR_CHANCE_WALL)


func _build_print(parent: Node3D, at: Vector3, size: Vector2, index: int, tear_chance: float = 0.0) -> void:
	var print_face := _group(parent, "Print", at)
	if tear_chance > 0.0 and _graffiti_rng.randf() < tear_chance:
		_decal(print_face, "Tear", Vector3(0, 0, 0.026), size, _tear_material())
	var cover := HEADLINE if index % 3 == 0 else PAPER
	var ink := PAPER if cover == HEADLINE else INK
	_block(print_face, "Paper", Vector3.ZERO, Vector3(size.x, size.y, 0.02), cover)
	_block(print_face, "Masthead", Vector3(0, size.y * 0.36, 0.012),
			Vector3(size.x * 0.88, size.y * 0.13, 0.008), ink)
	_text(print_face, POSTERS[index % POSTERS.size()], Vector3(0, 0, 0.019), size * Vector2(0.88, 0.57), ink)
	for line: int in 2:
		_block(print_face, "Rule", Vector3(-size.x * 0.1, -size.y * (0.34 + line * 0.08), 0.012),
				Vector3(size.x * (0.66 - line * 0.12), size.y * 0.025, 0.008), ink)


func _build_newsstand(stand: Node3D) -> void:
	_block(stand, "Counter", Vector3(0, 0.52, 0), Vector3(3.6, 1.04, 1.55), PAPER, true)
	_block(stand, "Backboard", Vector3(0, 1.52, -0.69), Vector3(3.6, 2.1, 0.16), INK, true)
	_block(stand, "Nameplate", Vector3(0, 2.9, 0.22), Vector3(3.65, 0.49, 0.14), PAPER)
	_text(stand, "JORNAL DA VITRINE", Vector3(0, 2.9, 0.3), Vector2(3.36, 0.36), INK)
	for side: float in [-1.0, 1.0]:
		_block(stand, "AwningPost", Vector3(side * 1.74, 1.79, 0.58), Vector3(0.10, 1.52, 0.10), INK)
	for stripe: int in 10:
		var color := PAPER if stripe % 2 == 0 else HEADLINE
		var x := -1.8 + 0.4 * stripe
		_block(stand, "AwningStripe", Vector3(x, 2.54, 0.2), Vector3(0.4, 0.09, 2.2), color, false, Vector3(0.19, 0, 0))
		_block(stand, "Valance", Vector3(x, 2.26, 1.27), Vector3(0.4, 0.19, 0.055), color)
	for index: int in 5:
		var x := -1.33 + index * 0.66
		_build_print(stand, Vector3(x, 1.75, -0.55), Vector2(0.50, 0.66), index)
		_block(stand, "Clip", Vector3(x, 2.10, -0.53), Vector3(0.11, 0.07, 0.04), STEEL)
		for copy: int in 4:
			_block(stand, "Newspaper", Vector3(x + copy * 0.018, 1.057 + copy * 0.034, 0.38),
					Vector3(0.52, 0.029, 0.54), PAPER.darkened(0.10 * (copy % 2)))
		_block(stand, "Headline", Vector3(x, 1.176, 0.47), Vector3(0.38, 0.01, 0.12), INK)
	_pickup(stand, 0, Vector3(-1.82, 0, 1.04))
	_pickup(stand, 2, Vector3(1.9, 0, 1.48), 0.35)
	_light(stand, Vector3(0, 2.4, 1.35), WARM_LIGHT, 6.0, 1.1)


func _build_poster_column(street: Node3D, at: Vector3) -> void:
	var column := _group(street, "PosterColumn", at)
	var body_at := Vector3(0, 1.75, 0)
	_mesh(column, _cylinder, "Drum", body_at, Vector3(2.4, 3.5, 2.4), _paint(INK))
	var shape := CylinderShape3D.new()
	shape.radius = 1.2
	shape.height = 3.5
	var body := StaticBody3D.new()
	body.name = "DrumBody"
	body.position = body_at
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	column.add_child(body)
	for y: float in [0.14, 3.36]:
		_mesh(column, _cylinder, "Rim", Vector3(0, y, 0), Vector3(2.56, 0.28, 2.56), _paint(HEADLINE))
	for index: int in 12:
		var angle := TAU * index / 12.0
		var panel := _group(column, "PosterPanel", Vector3(0, 0, 1.21).rotated(Vector3.UP, angle), angle)
		for row: int in 2:
			_build_print(panel, Vector3(0, 1.0 + 1.48 * row, 0), Vector2(0.61, 1.4), index + row, TEAR_CHANCE_COLUMN)


# --- leste: Galeria Luminosa --------------------------------------------------

func _build_gallery(gallery: Node3D) -> void:
	_build_gallery_floor(gallery)
	_build_arcade_yard(gallery)
	var bay_width := GALLERY_LENGTH / 3.0
	for side: int in 2:
		var sign := -1.0 if side == 0 else 1.0
		var turn := 0.0 if side == 0 else PI
		_block(gallery, "Storefronts", Vector3(GALLERY_LENGTH * 0.5, 3.2, sign * (GALLERY_HALF_WIDTH + 3.0)),
				Vector3(GALLERY_LENGTH, 6.4, 6.0), METAL, true)
		_block(gallery, "Sidewalk", Vector3(GALLERY_LENGTH * 0.5, 0.048, sign * (GALLERY_HALF_WIDTH - 0.85)),
				Vector3(GALLERY_LENGTH, 0.022, 1.7), SIDEWALK)
		_block(gallery, "NeonGuide", Vector3(GALLERY_LENGTH * 0.5, 0.062, sign * 4.45),
				Vector3(GALLERY_LENGTH, 0.012, 0.1), GALLERY_ACCENTS[side], false, Vector3.ZERO, true)
		for index: int in 3:
			var x := (index + 0.5) * bay_width
			var bay := _group(gallery, "Shopfront", Vector3(x, 0, sign * GALLERY_HALF_WIDTH), turn)
			var accent := GALLERY_ACCENTS[(index + side) % GALLERY_ACCENTS.size()]
			var title: String = GALLERY_SIGNS[side][index]
			_build_gallery_bay(bay, title, accent, side == 0 and index == 0)
			_light(gallery, Vector3(x, 5.5, sign * 4.8), accent, 12.0, 1.8)
	_build_gallery_roof(gallery)
	for x: float in [0.8, GALLERY_LENGTH - 0.8]:
		var turn := -PI * 0.5 if x < 1.0 else PI * 0.5
		_build_district_gate(gallery, Vector3(x, 0, 0), turn, "GALERIA LUMINOSA", GALLERY_ACCENTS[0], METAL)
		_light(gallery, Vector3(x, 5.8, 0), GALLERY_ACCENTS[0].lerp(PAINT_WHITE, 0.5), 12.0, 1.7)


# Pátio do Fliper: fileiras de gabinetes ao ar livre que ocupam o resto do bairro, ao norte
# da galeria coberta. Corredores de 4 m entre as fileiras, bons para lutar em 2D.
func _build_arcade_yard(gallery: Node3D) -> void:
	var yard := _group(gallery, "PatioDoFliper", Vector3(GALLERY_LENGTH * 0.5, 0, -29.5))
	for row: int in 3:
		var z := -12.0 + row * 12.0
		var accent := GALLERY_ACCENTS[row % GALLERY_ACCENTS.size()]
		for index: int in 4:
			var x := -7.5 + index * 5.0
			_build_arcade(_group(yard, "ArcadeCabinet", Vector3(x, 0, z - 0.46), PI), (index + row) % 3)
			_build_arcade(_group(yard, "ArcadeCabinet", Vector3(x, 0, z + 0.46)), (index + row + 1) % 3)
		for side: float in [-1.0, 1.0]:
			_block(yard, "RowPost", Vector3(side * 10.4, 1.6, z), Vector3(0.14, 3.2, 0.14), METAL, true)
		_block(yard, "RowNeon", Vector3(0, 3.2, z), Vector3(20.8, 0.1, 0.1), accent, false, Vector3.ZERO, true)
		_block(yard, "FloorGlow", Vector3(0, 0.06, z), Vector3(20.8, 0.01, 2.6), accent.darkened(0.55), false, Vector3.ZERO, true)
		if row == 1:
			_light(yard, Vector3(0, 4.0, z), accent.lerp(PAINT_WHITE, 0.4), 18.0, 2.0)
	var sign := _group(yard, "YardSign", Vector3(0, 0, -16.5))
	_block(sign, "Post", Vector3(-6.2, 2.6, 0), Vector3(0.2, 5.2, 0.2), METAL, true)
	_block(sign, "Post", Vector3(6.2, 2.6, 0), Vector3(0.2, 5.2, 0.2), METAL, true)
	_block(sign, "Board", Vector3(0, 4.7, 0), Vector3(12.8, 1.5, 0.2), INK)
	_text(sign, "PÁTIO DO FLIPER", Vector3(0, 4.7, 0.12), Vector2(11.6, 1.0), GALLERY_ACCENTS[1])
	_text(sign, "PÁTIO DO FLIPER", Vector3(0, 4.7, -0.12), Vector2(11.6, 1.0), GALLERY_ACCENTS[1], Vector3(0, PI, 0))
	for index: int in 3:
		_build_vending(yard, Vector3(13.2, 0, -10.0 + index * 9.0), GALLERY_ACCENTS[index % GALLERY_ACCENTS.size()])
	_pickup(yard, 0, Vector3(-11.5, 0, -6.0))
	_pickup(yard, 1, Vector3(11.0, 0, 6.0))
	_pickup(yard, 2, Vector3(-3.0, 0, 15.0))


func _build_gallery_bay(bay: Node3D, title: String, accent: Color, arcade: bool) -> void:
	_block(bay, "Sign", Vector3(0, 4.28, 0.10), Vector3(GALLERY_LENGTH / 3.0, 1.06, 0.20), INK)
	_text(bay, title, Vector3(0, 4.28, 0.21), Vector2(8.1, 0.70), accent)
	for y: float in [3.71, 4.85]:
		_block(bay, "Tube", Vector3(0, y, 0.20), Vector3(GALLERY_LENGTH / 3.0, 0.085, 0.10), accent, false, Vector3.ZERO, true)
	for side: float in [-1.0, 1.0]:
		var x := side * 2.55
		_panel(bay, "DisplayWindow", Vector3(x, 1.84, 0.08), Vector2(3.65, 2.75),
				accent.lerp(GLASS, 0.53), accent.darkened(0.48))
		for trim: float in [-1.0, 1.0]:
			_block(bay, "WindowTrim", Vector3(x + trim * 1.83, 1.84, 0.1), Vector3(0.1, 2.85, 0.09), STEEL)
		_block(bay, "DisplayShelf", Vector3(x, 0.92, 0.11), Vector3(3.6, 0.15, 0.12), STEEL)
		for index: int in 3:
			_block(bay, "Display", Vector3(x + (index - 1.0) * 0.86, 1.33 + 0.1 * index, 0.12),
					Vector3(0.44, 0.73 + 0.2 * index, 0.08), STEEL.darkened(0.35))
	_block(bay, "Door", Vector3(0, 1.43, 0.09), Vector3(1.35, 2.86, 0.10), METAL)
	_block(bay, "Handle", Vector3(0.37, 1.22, 0.16), Vector3(0.07, 0.34, 0.08), accent)
	if arcade:
		for index: int in 3:
			_build_arcade(_group(bay, "ArcadeCabinet", Vector3(-2.55 + 2.55 * index, 0, 1.0)), index)
	_pickup(bay, 0 if arcade else 1, Vector3(4.15, 0, 1.02))


func _build_arcade(cabinet: Node3D, index: int) -> void:
	var accent := GALLERY_ACCENTS[index]
	_block(cabinet, "Case", Vector3(0, 0.94, 0), Vector3(0.96, 1.88, 0.88), INK, true)
	_panel(cabinet, "Screen", Vector3(0, 1.46, 0.45), Vector2(0.67, 0.49), accent, accent.darkened(0.55))
	_block(cabinet, "Marquee", Vector3(0, 1.85, 0.46), Vector3(0.88, 0.26, 0.05), accent, false, Vector3.ZERO, true)
	_text(cabinet, ARCADE_TITLES[index], Vector3(0, 1.85, 0.49), Vector2(0.76, 0.18), INK)
	_block(cabinet, "Controls", Vector3(0, 1.05, 0.52), Vector3(0.92, 0.16, 0.44), STEEL, true)
	_block(cabinet, "Joystick", Vector3(-0.23, 1.18, 0.57), Vector3(0.06, 0.11, 0.06), PAINT_WHITE)
	for button: int in 3:
		_mesh(cabinet, _cylinder, "Button", Vector3(0.04 + button * 0.14, 1.14, 0.57),
				Vector3(0.09, 0.035, 0.09), _paint(GALLERY_ACCENTS[button], true))


func _build_gallery_roof(gallery: Node3D) -> void:
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_color = Color(0.23, 0.65, 0.76, 0.22)
	# Perfil do arco em (z, y), de uma fachada à outra.
	var profile := PackedVector2Array([
		Vector2(-GALLERY_HALF_WIDTH, 5.8), Vector2(-4.8, 6.7), Vector2(-2.6, 7.24),
		Vector2(0, 7.46), Vector2(2.6, 7.24), Vector2(4.8, 6.7), Vector2(GALLERY_HALF_WIDTH, 5.8),
	])
	for index: int in 7:
		var x := index * GALLERY_LENGTH / 6.0
		for side: float in [-1.0, 1.0]:
			_block(gallery, "ArchPost", Vector3(x, 2.9, side * (GALLERY_HALF_WIDTH - 0.14)),
					Vector3(0.24, 5.8, 0.24), STEEL, true)
		for joint: int in profile.size() - 1:
			var start := profile[joint]
			var end := profile[joint + 1]
			_beam(gallery, "Arch", Vector3(x, start.y, start.x), Vector3(x, end.y, end.x), 0.18, STEEL)
	for joint: int in profile.size() - 1:
		var start := profile[joint]
		var end := profile[joint + 1]
		var middle := (start + end) * 0.5
		var slope := -start.angle_to_point(end)
		_mesh(gallery, _quad, "CanopyGlass", Vector3(GALLERY_LENGTH * 0.5, middle.y + 0.08, middle.x),
				Vector3(GALLERY_LENGTH, start.distance_to(end), 1.0), glass, Vector3(slope + PI * 0.5, 0, 0))
	for joint: Vector2 in profile:
		_block(gallery, "Purlin", Vector3(GALLERY_LENGTH * 0.5, joint.y, joint.x),
				Vector3(GALLERY_LENGTH, 0.09, 0.09), STEEL)


# --- sul: Os Fundos ----------------------------------------------------------

func _build_backlot(backlot: Node3D) -> void:
	_build_backlot_floor(backlot)
	_build_district_gate(backlot, Vector3(0, 0, 31), PI, "OS FUNDOS", PAINT_YELLOW, INK)
	for index: int in BACKLOT_FRONTS.size():
		var front: Array = BACKLOT_FRONTS[index]
		var wall := _group(backlot, "FalseFront", front[0], front[1])
		_build_set_wall(wall, 6.5 + (index % 3) * 0.85, index % SET_TITLES.size())
	for side: float in [-1.0, 1.0]:
		for z: float in [35.5, 46.0, 58.0]:
			_build_spotlight(_group(backlot, "TripodSpot", Vector3(side * 6.2, 0, z), PI))
		_light(backlot, Vector3(side * 22.0, 6.6, 47.0), WARM_LIGHT, 18.0, 2.0)
	_build_camera_track(_group(backlot, "CameraTrack", Vector3(-9.5, 0, 49.0)))
	_build_scaffold(_group(backlot, "WalkableScaffold", Vector3(14, 0, 34)))
	_build_scaffold(_group(backlot, "WalkableScaffold", Vector3(-19, 0, 32)))
	for index: int in EQUIPMENT_SPOTS.size():
		_build_equipment(_group(backlot, "Equipment", EQUIPMENT_SPOTS[index]), 2 + index % 2, index % 3)


func _build_set_wall(wall: Node3D, height: float, index: int) -> void:
	var front := CANVAS.lerp(ACCENTS[(index * 2 + 2) % ACCENTS.size()], 0.26)
	_block(wall, "Plywood", Vector3(0, height * 0.5, 0), Vector3(7.1, height, 0.30), WOOD, true)
	_block(wall, "PaintedFace", Vector3(0, height * 0.5, 0.152), Vector3(7.05, height - 0.04, 0.012), front)
	_block(wall, "PaintedLintel", Vector3(0, height * 0.74, 0.168), Vector3(6.8, 0.36, 0.014), INK)
	_text(wall, SET_TITLES[index], Vector3(0, height * 0.87, 0.17),
			Vector2(6.4, 0.73), INK)
	for x: float in [-2.4, 0.0, 2.4]:
		_block(wall, "PaintedWindow", Vector3(x, height * 0.49, 0.167), Vector3(1.55, 2.1, 0.014), INK)
		_block(wall, "PaintedGlass", Vector3(x, height * 0.49, 0.179), Vector3(1.27, 1.78, 0.012),
				front.lerp(GLASS, 0.55))
	for x: float in [-3.35, -1.12, 1.12, 3.35]:
		_block(wall, "BackStud", Vector3(x, height * 0.5, -0.25), Vector3(0.16, height, 0.2), WOOD.darkened(0.28))
	for x: float in [-2.95, 2.95]:
		_beam(wall, "DiagonalBrace", Vector3(x, height * 0.76, -0.24), Vector3(x, 0.13, -2.8),
				0.18, WOOD.lightened(0.12), true)
		_block(wall, "BraceFoot", Vector3(x, 0.08, -2.75), Vector3(0.37, 0.16, 0.83), WOOD.darkened(0.22), true)
	_block(wall, "BackBinding", Vector3(0, height * 0.44, -0.35), Vector3(7.1, 0.18, 0.13), WOOD.darkened(0.24))
	_text(wall, "CENÁRIO %02d" % (index + 1), Vector3(0, 2.0, -0.162), Vector2(3.0, 0.45),
			PAINT_YELLOW, Vector3(0, PI, 0))
	# Grafite no avesso, num vão lateral entre os montantes.
	var side := 1.0 if _graffiti_rng.randf() < 0.5 else -1.0
	_graffiti(wall, Vector3(side * 2.24, 1.25, -0.165), Vector2(1.8, 1.3),
			_graffiti_rng.randf() < GRAFFITI_SET_PIECE_RATIO, Vector3(0, PI, 0))


func _build_spotlight(tripod: Node3D) -> void:
	var joint := Vector3(0, 1.55, 0)
	for leg: int in 3:
		var foot := Vector3(0, 0.09, 0.68).rotated(Vector3.UP, leg * TAU / 3.0)
		_beam(tripod, "Leg", joint, foot, 0.11, STEEL, true)
		_block(tripod, "Foot", Vector3(foot.x, 0.065, foot.z), Vector3(0.23, 0.13, 0.23), METAL)
	_block(tripod, "Mast", Vector3(0, 1.65, 0), Vector3(0.16, 1.1, 0.16), STEEL)
	var head := _group(tripod, "Reflector", Vector3(0, 2.28, 0))
	head.rotation.x = 0.24
	_block(head, "Housing", Vector3.ZERO, Vector3(0.88, 0.65, 0.58), METAL)
	_block(head, "Lamp", Vector3(0, 0, 0.306), Vector3(0.68, 0.47, 0.03), WARM_LIGHT,
			false, Vector3.ZERO, true)
	for side: float in [-1.0, 1.0]:
		_block(head, "BarnDoor", Vector3(side * 0.43, 0, 0.45), Vector3(0.055, 0.67, 0.35), METAL,
				false, Vector3(0, side * 0.42, 0))
	_light(tripod, Vector3(0, 3.4, 1.7), WARM_LIGHT, 12.0, 1.9)
	var spot := SpotLight3D.new()
	spot.name = "StageSpot"
	spot.position = Vector3(0, 0, 0.34)
	spot.rotation.y = PI
	spot.light_color = WARM_LIGHT
	spot.light_energy = 4.0
	spot.spot_range = 15.0
	spot.spot_angle = 27.0
	spot.spot_attenuation = 0.65
	spot.shadow_enabled = false
	head.add_child(spot)
	var cone := CylinderMesh.new()
	cone.top_radius = 2.4
	cone.bottom_radius = 0.18
	cone.height = 7.2
	cone.radial_segments = 24
	cone.cap_top = false
	cone.cap_bottom = false
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.albedo_color = Color(1.0, 0.87, 0.52, 0.035)
	glow.emission_enabled = true
	glow.emission = WARM_LIGHT
	glow.emission_energy_multiplier = 1.6
	_mesh(head, cone, "VisibleBeam", Vector3(0, 0, 3.96), Vector3.ONE, glow, Vector3(PI * 0.5, 0, 0))


func _build_camera_track(track: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		_block(track, "Rail", Vector3(side * 0.78, 0.07, 0), Vector3(0.075, 0.14, 14.8), STEEL)
	for index: int in 18:
		_block(track, "Sleeper", Vector3(0, 0.025, -7.10 + index * 0.835), Vector3(1.9, 0.05, 0.21), WOOD)
	var dolly := _group(track, "CameraDolly", Vector3(0, 0, 2.2))
	_block(dolly, "Platform", Vector3(0, 0.34, 0), Vector3(1.95, 0.22, 1.55), STEEL, true)
	_block(dolly, "Pier", Vector3(0, 0.83, 0), Vector3(0.19, 0.8, 0.19), METAL)
	_block(dolly, "Camera", Vector3(0, 1.38, 0), Vector3(0.59, 0.45, 0.84), INK, true)
	_mesh(dolly, _cylinder, "Lens", Vector3(0, 1.35, 0.51), Vector3(0.27, 0.25, 0.27), _paint(METAL),
			Vector3(PI * 0.5, 0, 0))
	_mesh(dolly, _cylinder, "Optics", Vector3(0, 1.35, 0.64), Vector3(0.20, 0.02, 0.20), _paint(GLASS),
			Vector3(PI * 0.5, 0, 0))
	_block(dolly, "Recording", Vector3(0.23, 1.56, 0.429), Vector3(0.09, 0.045, 0.02),
			SIGNAL_RED, false, Vector3.ZERO, true)
	for x: float in [-0.78, 0.78]:
		for z: float in [-0.54, 0.54]:
			_mesh(dolly, _cylinder, "Wheel", Vector3(x, 0.2, z), Vector3(0.19, 0.13, 0.19),
					_paint(METAL), Vector3(0, 0, PI * 0.5))


func _build_scaffold(scaffold: Node3D) -> void:
	# As duas rampas têm corrida de 6 m para 2,5 m de subida (~22,6°).
	_build_stairs(scaffold, Vector3(0, 0, 0), Vector3(0, 2.5, 6), 3.0)
	_build_scaffold_deck(scaffold, Vector3(0, 2.5, 8.5), 5.0)
	_build_stairs(scaffold, Vector3(0, 2.5, 11), Vector3(0, 5.0, 17), 3.0)
	_build_scaffold_deck(scaffold, Vector3(0, 5.0, 20.0), 6.0)
	_block(scaffold, "CanvasBackdrop", Vector3(0, 6.25, 22.85), Vector3(9.2, 2.5, 0.19), CANVAS, true)
	_text(scaffold, "CORTA!", Vector3(0, 6.28, 22.74), Vector2(6.8, 1.1), INK, Vector3(0, PI, 0))
	_block(scaffold, "Landing", Vector3(4.05, 3.59, 19.95), Vector3(2.2, 0.22, 3.0), STEEL, true)
	_block(scaffold, "Landing", Vector3(6.30, 2.34, 19.95), Vector3(2.2, 0.22, 3.0), STEEL, true)
	_block(scaffold, "Landing", Vector3(8.35, 1.09, 19.95), Vector3(1.8, 0.22, 3.0), STEEL, true)


func _build_scaffold_deck(scaffold: Node3D, center: Vector3, depth: float) -> void:
	var deck := _group(scaffold, "ScaffoldLevel", center)
	_block(deck, "WalkableDeck", Vector3(0, -0.13, 0), Vector3(6.0, 0.26, depth), STEEL, true)
	for side: float in [-1.0, 1.0]:
		var x := side * 2.88
		for end: float in [-1.0, 1.0]:
			var z := end * (depth * 0.5 - 0.16)
			_block(deck, "Upright", Vector3(x, (1.03 - center.y) * 0.5, z),
					Vector3(0.18, center.y + 1.03, 0.18), METAL, true)
		for y: float in [0.5, 1.0]:
			_block(deck, "Guardrail", Vector3(x, y, 0), Vector3(0.09, 0.09, depth), STEEL)
		_beam(deck, "CrossBrace", Vector3(x, -center.y + 0.18, -depth * 0.5 + 0.16),
				Vector3(x, -0.28, depth * 0.5 - 0.16), 0.10, METAL)
		_beam(deck, "CrossBrace", Vector3(x, -center.y + 0.18, depth * 0.5 - 0.16),
				Vector3(x, -0.28, -depth * 0.5 + 0.16), 0.10, METAL)
		for stripe: int in 9:
			_block(deck, "WarningTape", Vector3(side * 2.991, -0.13, (stripe - 4.0) * depth / 9.0),
					Vector3(0.022, 0.21, depth / 9.0), PAINT_YELLOW if stripe % 2 == 0 else INK)


func _build_equipment(equipment: Node3D, cases: int, variant: int) -> void:
	for index: int in cases:
		var y := 0.36 + index * 0.70
		var x := 0.12 * (index % 2)
		_block(equipment, "FlightCase", Vector3(x, y, 0), Vector3(1.58, 0.70, 1.12), METAL, true)
		for side: float in [-1.0, 1.0]:
			_block(equipment, "CaseTrim", Vector3(x, y + side * 0.32, 0), Vector3(1.62, 0.06, 1.16), STEEL)
			_block(equipment, "Latch", Vector3(x + side * 0.54, y + 0.09, 0.577), Vector3(0.16, 0.21, 0.05), STEEL)
		_text(equipment, "CENA %02d" % (variant * 3 + index + 1), Vector3(x, y, 0.574),
				Vector2(0.66, 0.22), PAINT_YELLOW)
	for side: float in [-1.0, 1.0]:
		_mesh(equipment, _cylinder, "ReelFlange", Vector3(1.53 + side * 0.26, 0.43, 0.25),
				Vector3(0.82, 0.085, 0.82), _paint(WOOD), Vector3(0, 0, PI * 0.5))
	_mesh(equipment, _torus, "CableCoil", Vector3(1.53, 0.41, 0.25), Vector3(0.36, 1.55, 0.36),
			_paint(INK), Vector3(0, 0, PI * 0.5))
	_pickup(equipment, variant, Vector3(-0.89, 0, 1.00), 0.23)
	_pickup(equipment, (variant + 1) % 3, Vector3(1.14, 0, 1.25), -0.4)


# --- norte: Torre do Sinal ----------------------------------------------------

func _build_signal_district(district: Node3D) -> void:
	_build_signal_floor(district)
	_build_district_gate(district, Vector3(0, 0, -31), 0.0, "TORRE DO SINAL", PAINT_WHITE, HEADLINE)
	_light(district, Vector3(-24, 5.0, -48), DISPLAY_LIGHT, 16.0, 1.7)
	_light(district, Vector3(12.3, 6.0, -58.0), SIGNAL_RED, 13.0, 1.8)
	# O piso existente fornece a colisão contínua entre a praça e a laje.
	var slab := _group(district, "SignalSlab", Vector3(0, 0, -43.9))
	_block(slab, "ConcretePad", Vector3(0, 0.018, 0), Vector3(34.0, 0.034, 22.2), CONCRETE,
			false, Vector3.ZERO, false, _surface(SURFACE_CONCRETE, CONCRETE, {&"spot_color": CONCRETE.darkened(0.25), &"spot_amount": 0.15}))
	for x: float in [-11.3, 0.0, 11.3]:
		_block(slab, "Joint", Vector3(x, 0.037, 0), Vector3(0.035, 0.008, 22.14), CONCRETE.darkened(0.28))
	for z: float in [-10.0, -5.0, 0.0, 5.0, 10.0]:
		_block(slab, "Joint", Vector3(0, 0.038, z), Vector3(33.90, 0.008, 0.035), CONCRETE.darkened(0.28))
	for side: float in [-1.0, 1.0]:
		var fence := _group(slab, "EdgeFence", Vector3(side * 16.95, 0, 0), PI * 0.5)
		_build_signal_fence(fence, 20.5)
		var rear := _group(slab, "RearFence", Vector3(side * 10.9, 0, -11.03))
		_build_signal_fence(rear, 10.0)
		_light(slab, Vector3(side * 16.2, 3.3, -7.8), SIGNAL_RED, 9.0, 0.95)
		_light(slab, Vector3(side * 16.2, 4.2, 7.2), DISPLAY_LIGHT, 12.0, 0.85)
	_text(slab, "TORRE DO SINAL", Vector3(0, 0.046, 8.4), Vector2(11.0, 1.1), PAINT_WHITE, Vector3(-PI * 0.5, 0, 0))
	_build_signal_tower(_group(district, "TransmissionTower", Vector3(12.3, 0, -59.85)))
	_build_van(district, Vector3(-23.0, 0, -49.0))
	_pickup(district, 0, Vector3(-15.3, 0, -52.8))
	_pickup(district, 1, Vector3(15.2, 0, -34.4))


func _build_signal_fence(fence: Node3D, length: float) -> void:
	_solid(fence, "Fence", Vector3(0, 0.56, 0), Vector3(length, 1.12, 0.17))
	for y: float in [0.23, 0.63, 1.10]:
		_block(fence, "Rail", Vector3(0, y, 0), Vector3(length, 0.08, 0.09), STEEL)
	var divisions := ceili(length / 1.85)
	for index: int in divisions + 1:
		var x := length * (float(index) / divisions - 0.5)
		_block(fence, "Post", Vector3(x, 0.59, 0), Vector3(0.13, 1.18, 0.13), METAL)
		if index % 3 == 0:
			_block(fence, "Reflector", Vector3(x, 1.18, 0), Vector3(0.17, 0.065, 0.17),
					SIGNAL_RED, false, Vector3.ZERO, true)


func _build_signal_tower(tower: Node3D) -> void:
	_block(tower, "ConcreteFooting", Vector3(0, 0.72, 0), Vector3(9.6, 1.44, 9.6), CONCRETE, true, Vector3.ZERO, false,
			_surface(SURFACE_CONCRETE, CONCRETE, {&"spot_color": CONCRETE.darkened(0.25), &"spot_amount": 0.15}))
	_block(tower, "Sign", Vector3(0, 3.9, 4.78), Vector3(10.5, 3.5, 0.30), INK)
	_text(tower, "NO AR", Vector3(0, 3.9, 4.95), Vector2(9.7, 2.6), SIGNAL_RED)
	for side: float in [-1.0, 1.0]:
		_block(tower, "SignBeacon", Vector3(side * 4.65, 5.3, 4.96), Vector3(0.35, 0.17, 0.12),
				SIGNAL_RED, false, Vector3.ZERO, true)
		_beam(tower, "SignPost", Vector3(side * 3.43, 1.17, 4.63), Vector3(side * 3.43, 5.6, 4.63), 0.17, STEEL)

	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for tier: int in 8:
		var base_y := 1.44 + 7.0 * tier
		var base_width := lerpf(4.46, 1.05, tier / 8.0)
		var top_width := lerpf(4.46, 1.05, (tier + 1) / 8.0)
		for index: int in corners.size():
			var a := corners[index]
			var b := corners[(index + 1) % corners.size()]
			var low_a := Vector3(a.x * base_width, base_y, a.y * base_width)
			var low_b := Vector3(b.x * base_width, base_y, b.y * base_width)
			var top_a := Vector3(a.x * top_width, base_y + 7.0, a.y * top_width)
			var top_b := Vector3(b.x * top_width, base_y + 7.0, b.y * top_width)
			_beam(tower, "TowerLeg", low_a, top_a, 0.34, STEEL)
			_beam(tower, "CrossTie", low_a, low_b, 0.22, STEEL)
			_beam(tower, "Lattice", low_a, top_b, 0.15, METAL.lightened(0.14))
			_beam(tower, "Lattice", low_b, top_a, 0.15, METAL.lightened(0.14))
		if tier in [2, 5, 7]:
			_block(tower, "Beacon", Vector3(0, base_y + 0.2, base_width + 0.16), Vector3(0.45, 0.38, 0.26),
					SIGNAL_RED, false, Vector3.ZERO, true)

	_block(tower, "AntennaMast", Vector3(0, 61.4, 0), Vector3(0.31, 8.0, 0.31), STEEL)
	_block(tower, "MastBeacon", Vector3(0, 65.6, 0), Vector3(0.62, 0.47, 0.62), SIGNAL_RED, false, Vector3.ZERO, true)
	for y: float in [58.4, 61.0, 63.2]:
		_block(tower, "Antenna", Vector3(0, y, 0), Vector3(3.3, 0.09, 0.09), STEEL)
		_block(tower, "Antenna", Vector3(0, y, 0), Vector3(0.09, 0.09, 2.5), STEEL)
	var dish_mesh := _make_dish_mesh()
	_build_signal_dish(tower, Vector3(3.0, 19.0, 3.15), 0.42, 3.0, dish_mesh)
	_build_signal_dish(tower, Vector3(-2.65, 29.5, 2.65), -0.62, 2.35, dish_mesh)
	_build_signal_dish(tower, Vector3(1.74, 43.4, 2.05), 0.16, 1.6, dish_mesh)


func _make_dish_mesh() -> ArrayMesh:
	# Paraboloide unitário voltado para +Z, com profundidade de 0,32 no aro.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment: int in DISH_SEGMENTS:
		var a := Vector2.from_angle(TAU * segment / DISH_SEGMENTS)
		var b := Vector2.from_angle(TAU * (segment + 1) / DISH_SEGMENTS)
		for ring: int in DISH_RINGS:
			var r0 := float(ring) / DISH_RINGS
			var r1 := float(ring + 1) / DISH_RINGS
			var z0 := 0.32 * r0 * r0
			var z1 := 0.32 * r1 * r1
			var fan := PackedVector3Array([Vector3(a.x * r0, a.y * r0, z0)])
			if ring > 0:
				fan.append(Vector3(b.x * r0, b.y * r0, z0))
			fan.append(Vector3(b.x * r1, b.y * r1, z1))
			fan.append(Vector3(a.x * r1, a.y * r1, z1))
			surface.add_triangle_fan(fan)
	surface.generate_normals()
	surface.index()
	return surface.commit()


func _build_signal_dish(tower: Node3D, at: Vector3, yaw: float, radius: float, dish_mesh: ArrayMesh) -> void:
	var dish := _group(tower, "SatelliteDish", at, yaw)
	dish.rotation.x = -0.16
	var shell := StandardMaterial3D.new()
	shell.albedo_color = Color(0.72, 0.74, 0.78)
	shell.metallic = 0.42
	shell.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh(dish, dish_mesh, "ParabolicReflector", Vector3.ZERO, Vector3.ONE * radius, shell)
	var feed := Vector3(0, 0, radius * 0.76)
	_mesh(dish, _sphere, "FeedHorn", feed, Vector3.ONE * radius * 0.1, _paint(METAL))
	for index: int in 3:
		var rim := Vector2.from_angle(TAU * index / 3.0) * radius * 0.9
		_beam(dish, "FeedSupport", Vector3(rim.x, rim.y, radius * 0.2592), feed, 0.055, STEEL)



# --- rampas metálicas ---------------------------------------------------------

func _build_stairs(routes: Node3D, bottom: Vector3, top: Vector3, width: float) -> void:
	var run := top - bottom
	var length := run.length()
	var pitch := atan2(run.y, absf(run.z)) * (1.0 if run.z < 0.0 else -1.0)
	var normal := Vector3.UP.rotated(Vector3.RIGHT, pitch)
	var stairs := _group(routes, "MetalStairs", (bottom + top) * 0.5 - normal * 0.12)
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
			_build_live_screen(screens, Vector3(-2.0, 11.6, 0.2), Vector2(12.0, 5.0))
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


# Telão ao vivo (tarefa 048): a moldura do anúncio, e a imagem vem da câmera de um
# drone, montada pelo LiveScreen em tempo de jogo.
func _build_live_screen(parent: Node, at: Vector3, size: Vector2) -> void:
	var screen := _group(parent, "LiveScreen", at)
	_frame(screen, size)
	var feed := Node3D.new()
	feed.name = "Feed"
	feed.set_script(load("res://scripts/world/live_screen.gd"))
	feed.set(&"size", size)
	screen.add_child(feed, true)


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
	for index: int in PLAZA_PROPS[side_index].size():
		var x := -24.0 + index * 6.0
		match PLAZA_PROPS[side_index][index]:
			"lamp":
				_build_lamp(props, Vector3(x, 0, 2.5))
			"bench":
				_build_bench(props, Vector3(x, 0, 1.3))
			"totem":
				_build_totem(props, Vector3(x, 0, 1.7))
			"vending":
				_build_vending(props, Vector3(x, 0, 0.55), ACCENTS[5] if side_index == 0 else ACCENTS[0])
			"van":
				_build_van(props, Vector3(x, 0, 2.2))
			"kiosk":
				_build_kiosk(props, Vector3(x, 0, 1.6))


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


func _build_vending(parent: Node, at: Vector3, accent: Color) -> void:
	var machine := _group(parent, "Vending", at)
	_block(machine, "Body", Vector3(0, 1.0, 0), Vector3(1.1, 2.0, 0.75), accent.darkened(0.2), true)
	_block(machine, "Glass", Vector3(-0.12, 1.25, 0.385), Vector3(0.7, 1.2, 0.02), DISPLAY_LIGHT, false, Vector3.ZERO, true)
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
		var units: Array[Transform3D] = []
		var x := -84.0
		while x < 84.0:
			var width := _rng.randf_range(10.0, 18.0)
			var height := _rng.randf_range(26.0, 62.0)
			var color := BUILDING_COLORS[_rng.randi() % BUILDING_COLORS.size()]
			var center := Vector3(x + width * 0.5, height * 0.5, -7.2)
			var size := Vector3(width - 0.3, height, 14.0)
			_mesh(frame, _box, "Building", center, size,
					_building_material(color, 0.3 + 0.1 * (_rng.randi() % 3), BLOCK_WINDOW_CELL, 5.0))
			_block(frame, "ShopBand", Vector3(x + width * 0.5, 3.6, 0.05), Vector3(width - 1.0, 0.9, 0.12),
					ACCENTS[_rng.randi() % ACCENTS.size()], false, Vector3.ZERO, true)
			_block(frame, "ShopGlass", Vector3(x + width * 0.5, 1.6, 0.04), Vector3(width - 2.0, 2.4, 0.08), GLASS.darkened(0.35), false, Vector3.ZERO, true)
			var blade_sign := _rng.randf() < 0.6
			# As pontas da fileira ficam atrás da fileira das bordas vizinhas (|x| > CITY);
			# o metro a menos deixa espaço para a varanda da fileira vizinha, que sai 0,9 m.
			_facade_relief(frame, units, center, size, [Vector3.BACK], 5.0, BLOCK_WINDOW_CELL, color, blade_sign, CITY - 1.0)
			if blade_sign:
				var accent := ACCENTS[_rng.randi() % ACCENTS.size()]
				var tall := _rng.randf_range(5.0, 9.0)
				var sign := _group(frame, "BladeSign", Vector3(x + width * 0.5, 9.0 + tall * 0.5, 0.75))
				_block(sign, "Body", Vector3.ZERO, Vector3(0.22, tall, 1.1), METAL)
				var word := _vertical(_next_word())
				for face: float in [-1.0, 1.0]:
					_block(sign, "Glow", Vector3(face * 0.115, 0, 0), Vector3(0.02, tall - 0.2, 0.92), accent, false, Vector3.ZERO, true)
					_text(sign, word, Vector3(face * 0.13, 0, 0), Vector2(0.72, tall - 0.6), PAINT_WHITE, Vector3(0, face * PI * 0.5, 0))
			x += width
		_multimesh(frame, "AirConditioners", units, _paint(AC_COLOR))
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
