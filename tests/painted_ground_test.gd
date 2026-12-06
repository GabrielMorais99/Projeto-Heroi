extends SceneTree

const CITY_SCENE := "res://scenes/world/hero_city.tscn"
const MAIN_SCENE := "res://scenes/main.tscn"
const PAINTED_SHADER := "res://shaders/painted_surface.gdshader"
const ASPHALT_SLABS: Array[String] = ["GroundNorth", "GroundSouth", "GroundWest", "GroundEast"]

var _failed: bool = false


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	_check(false, "o teste do chão pintado excedeu 60 s")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _run() -> void:
	var city := (load(CITY_SCENE) as PackedScene).instantiate()
	root.add_child(city)
	var ground := city.get_node("Ground")

	for slab: String in ASPHALT_SLABS:
		_check(_surface_of(ground.get_node_or_null(slab)) == 0, "%s é asfalto pintado" % slab)
		_check(ground.get_node_or_null(slab + "Body") is StaticBody3D, "%s mantém a colisão" % slab)
	var avenue_material := _painted(ground.get_node_or_null("Avenue"))
	_check(_surface_of(ground.get_node_or_null("Avenue")) == 0, "a avenida é asfalto pintado")

	var asphalt_color: Color = avenue_material.get_shader_parameter(&"albedo") if avenue_material else Color.BLACK
	var dashes := 0
	var dashes_ok := true
	var sidewalks := 0
	var sidewalks_ok := true
	var sidewalk_boxes: Array[AABB] = []
	for child: Node in ground.get_children():
		if child.name.begins_with("LaneDash") or child.name.begins_with("Crosswalk") \
				or child.name.begins_with("AvenueEdge") or child.name.begins_with("RingDash"):
			dashes += 1
			var material := _painted(child)
			dashes_ok = dashes_ok and material != null and _surface_of(child) == 2 \
					and (material.get_shader_parameter(&"under_color") as Color).is_equal_approx(asphalt_color)
		elif child.name.begins_with("Sidewalk"):
			sidewalks += 1
			var material := _painted(child)
			sidewalks_ok = sidewalks_ok and material != null and _surface_of(child) == 1 \
					and float(material.get_shader_parameter(&"curb_width")) > 0.0
			var piece := child as Node3D
			sidewalk_boxes.append(AABB(piece.position - piece.scale * 0.5, piece.scale))
	_check(dashes > 0 and dashes_ok, "faixas, tracejados e bordas são pintura gasta sobre o asfalto (%d)" % dashes)
	_check(sidewalks > 0 and sidewalks_ok, "calçadas são piso com meio-fio (%d)" % sidewalks)
	var overlap := 0.0
	for i: int in sidewalk_boxes.size():
		for j: int in range(i + 1, sidewalk_boxes.size()):
			var shared := sidewalk_boxes[i].intersection(sidewalk_boxes[j])
			overlap = maxf(overlap, shared.size.x * shared.size.z)
	_check(overlap < 0.01, "nenhuma calçada se sobrepõe a outra (meio-fio sem cintilar nas quinas)")

	var signal_concrete := city.get_node_or_null("Districts/TorreDoSinal/SignalConcreteFloor/Concrete")
	_check(_surface_of(signal_concrete) == 3, "o piso da Torre do Sinal é concreto pintado")
	_check(_surface_of(city.find_child("ConcretePad", true, false)) == 3, "a laje da Torre do Sinal é concreto pintado")
	var stone := city.get_node_or_null("Districts/RuaDasBancas/CreamStoneFloor/Stone")
	var stone_material := _painted(stone)
	_check(stone_material != null and _surface_of(stone) == 1
			and stone_material.get_shader_parameter(&"tile_offset") == Vector2(-62, -28),
			"as pedras da Rua das Bancas são piso alinhado às juntas")
	city.free()

	var main := (load(MAIN_SCENE) as PackedScene).instantiate()
	var plaza := main.get_node("Floor") as CSGBox3D
	var plaza_material := plaza.material as ShaderMaterial if plaza else null
	_check(plaza_material != null and plaza_material.shader.resource_path == PAINTED_SHADER
			and int(plaza_material.get_shader_parameter(&"surface")) == 1
			and plaza_material.get_shader_parameter(&"tile_size") == Vector2(4, 4)
			and plaza_material.get_shader_parameter(&"tile_offset") == Vector2(2, 2),
			"a praça é piso pintado em placas de 4 m alinhadas às juntas")
	main.free()

	var code := (load(PAINTED_SHADER) as Shader).code
	for token: String in ["silhouette_mode", "hint_enum", "fwidth"]:
		_check(code.contains(token), "o shader pintado usa %s" % token)
	quit(1 if _failed else 0)


func _painted(node: Node) -> ShaderMaterial:
	var mesh := node as MeshInstance3D
	if mesh == null:
		return null
	var material := mesh.material_override as ShaderMaterial
	if material == null or material.shader == null or material.shader.resource_path != PAINTED_SHADER:
		return null
	return material


func _surface_of(node: Node) -> int:
	var material := _painted(node)
	return int(material.get_shader_parameter(&"surface")) if material else -1

