extends SceneTree

const CITY_SCENE := "res://scenes/world/hero_city.tscn"
const BUILDING_SHADER := "res://shaders/building.gdshader"
const OUTSKIRT_FRAMES: Array[String] = ["North", "South", "West", "East"]
const SHADER_TOKENS: Array[String] = [
	"edge_margin", "curtain_ratio", "blind_ratio", "grime_strength", "silhouette_mode", "fwidth",
	# A mesma conta da grade de `_grid` abaixo e de `_window_grid` no gerador.
	"floor((2.0 * face_half - 2.0 * edge_margin) / window_cell.x + 0.001)",
	"floor((top - top_margin - base_height) / window_cell.y + 0.001)",
	"float start = face_center - 0.5 * columns * window_cell.x;",
]
const FACE_GAP: float = 0.6
const RELIEF_FLOOR: float = 8.0
const PLACE_TOLERANCE: float = 0.02
# Posições do relevo em relação ao centro da coluna e à linha do andar (ver o gerador).
const AC_LIFT: float = 0.335
const AC_SIDE_INSET: float = 0.3
const BALCONY_WIDTH: float = 0.85
const BALCONY_LIFTS: Array[float] = [-0.07, 0.475]
const BALCONY_THICK: float = 0.08
const UNIT_BOX := AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)

var _failed: bool = false
var _buildings: Array[Dictionary] = []
var _scenery: Array[Dictionary] = []


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	_check(false, "o teste dos prédios pintados excedeu 60 s")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _run() -> void:
	var city := (load(CITY_SCENE) as PackedScene).instantiate()
	root.add_child(city)
	_collect(city)

	var shaded := 0
	for building: Dictionary in _buildings:
		shaded += 1 if building.material != null else 0
	_check(_buildings.size() > 0 and shaded == _buildings.size(),
			"todo Building e Skyline usa o building.gdshader (%d/%d)" % [shaded, _buildings.size()])
	var code := (load(BUILDING_SHADER) as Shader).code
	for token: String in SHADER_TOKENS:
		_check(code.contains(token), "o shader dos prédios usa %s" % token)

	var blocks_units := city.get_node_or_null("Blocks/AirConditioners") as MultiMeshInstance3D
	_check(blocks_units != null and blocks_units.multimesh.instance_count > 0,
			"os quarteirões têm ar-condicionado num MultiMesh")
	var units: Array[MultiMeshInstance3D] = []
	if blocks_units:
		units.append(blocks_units)
	for frame: String in OUTSKIRT_FRAMES:
		var frame_units := city.get_node_or_null("Outskirts/%s/AirConditioners" % frame) as MultiMeshInstance3D
		_check(frame_units != null and frame_units.multimesh.instance_count > 0,
				"a borda %s tem ar-condicionado num MultiMesh" % frame)
		if frame_units:
			units.append(frame_units)

	var buffers_ok := true
	for node: MultiMeshInstance3D in units:
		buffers_ok = buffers_ok and node.multimesh.buffer.size() == node.multimesh.instance_count * 12
	_check(buffers_ok, "o buffer de cada MultiMesh de ar-condicionado tem as 12 floats de cada instância")
	var unit_count := 0
	var unit_errors: Array[String] = []
	for node: MultiMeshInstance3D in units:
		for instance: Transform3D in _instances(node):
			unit_count += 1
			var error := _check_on_grid(node.global_transform * instance.origin, 0.0, FACE_GAP, true)
			if error != "" and unit_errors.size() < 3:
				unit_errors.append(error)
	_check(unit_count > 0 and unit_errors.is_empty(),
			"cada ar-condicionado está numa coluna e linha da grade de uma face de rua (%d) %s" % [unit_count, unit_errors])

	var balconies := city.find_children("Balconies*", "MultiMeshInstance3D", true, false)
	var balcony_errors: Array[String] = []
	var balcony_parts := 0
	for node: MultiMeshInstance3D in balconies:
		var multimesh := (node as MultiMeshInstance3D).multimesh
		if multimesh.buffer.size() != multimesh.instance_count * 12 and balcony_errors.size() < 3:
			balcony_errors.append("buffer incompleto em %s" % node.get_path())
		for instance: Transform3D in _instances(node):
			balcony_parts += 1
			var error := _check_on_grid(node.global_transform * instance.origin, -0.1, 1.0, false)
			if error != "" and balcony_errors.size() < 3:
				balcony_errors.append(error)
	_check(balconies.size() > 0 and balcony_parts > 0 and balcony_errors.is_empty(),
			"as varandas ficam na grade, coladas na face (%d peças em %d prédios) %s" % [balcony_parts, balconies.size(), balcony_errors])

	var loose := 0
	for node: Node in city.find_children("*", "MeshInstance3D", true, false):
		if node.name.begins_with("AirConditioner") or node.name.begins_with("Balcon"):
			loose += 1
	_check(loose == 0, "nenhum ar-condicionado ou varanda virou nó solto (%d)" % loose)

	var clashes: Array[String] = []
	var relief: Array[MultiMeshInstance3D] = []
	relief.append_array(units)
	for node: MultiMeshInstance3D in balconies:
		relief.append(node)
	for node: MultiMeshInstance3D in relief:
		for instance: Transform3D in _instances(node):
			var box := (node.global_transform * instance) * UNIT_BOX
			box = box.grow(-0.02)
			for piece: Dictionary in _scenery:
				if box.intersects(piece.box) and clashes.size() < 4:
					clashes.append("%s x %s" % [node.name, piece.name])
	_check(clashes.is_empty(), "o relevo não atravessa outras peças do cenário %s" % [clashes])

	city.free()
	quit(1 if _failed else 0)


func _collect(node: Node) -> void:
	var mesh := node as MeshInstance3D
	if mesh:
		if node.name.begins_with("Building") or node.name.begins_with("Skyline"):
			var material := mesh.material_override as ShaderMaterial
			if material and material.shader and material.shader.resource_path != BUILDING_SHADER:
				material = null
			var transform := mesh.global_transform
			var half := 0.5 * Vector3(
				absf(transform.basis.x.x) + absf(transform.basis.y.x) + absf(transform.basis.z.x),
				absf(transform.basis.x.y) + absf(transform.basis.y.y) + absf(transform.basis.z.y),
				absf(transform.basis.x.z) + absf(transform.basis.y.z) + absf(transform.basis.z.z))
			_buildings.append({"center": transform.origin, "half": half, "material": material})
		elif mesh.mesh:
			# O relevo começa no 2º andar da grade (≥ 8 m); o que fica abaixo não pode cruzar com ele.
			var box := mesh.global_transform * mesh.get_aabb()
			if box.end.y > RELIEF_FLOOR:
				_scenery.append({"name": String(mesh.get_path()).get_file(), "box": box})
	for child: Node in node.get_children():
		_collect(child)


# O buffer do MultiMesh: por instância, 3 linhas de (base, origem). No headless,
# `get_instance_transform` não lê de volta; o buffer gravado na cena, sim.
func _instances(node: MultiMeshInstance3D) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	var data := node.multimesh.buffer
	for index: int in node.multimesh.instance_count:
		var at := index * 12
		if at + 11 >= data.size():
			break
		var basis := Basis(
			Vector3(data[at], data[at + 4], data[at + 8]),
			Vector3(data[at + 1], data[at + 5], data[at + 9]),
			Vector3(data[at + 2], data[at + 6], data[at + 10]))
		result.append(Transform3D(basis, Vector3(data[at + 3], data[at + 7], data[at + 11])))
	return result


# Mesma conta do building.gdshader e de `_window_grid` no gerador.
func _grid(length: float, top: float, material: ShaderMaterial) -> Vector2i:
	var cell: Vector2 = material.get_shader_parameter(&"window_cell")
	var base := float(material.get_shader_parameter(&"base_height"))
	var edge := float(material.get_shader_parameter(&"edge_margin"))
	var top_margin := float(material.get_shader_parameter(&"top_margin"))
	return Vector2i(
		maxi(0, floori((length - 2.0 * edge) / cell.x + 0.001)),
		maxi(0, floori((top - top_margin - base) / cell.y + 0.001)))


# "" se `point` está diante de uma face de prédio voltada para fora (gap entre
# `min_gap` e `max_gap`), a partir da 2ª linha da grade e na posição exata que o
# gerador usa em relação ao centro da coluna e à linha do andar: ar-condicionado
# (`unit`) ou peça de varanda (laje, peitoril da frente ou dos lados).
func _check_on_grid(point: Vector3, min_gap: float, max_gap: float, unit: bool) -> String:
	for building: Dictionary in _buildings:
		var material: ShaderMaterial = building.material
		if material == null:
			continue
		var center: Vector3 = building.center
		var half: Vector3 = building.half
		for normal: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var tangent := Vector3(absf(normal.z), 0, absf(normal.x))
			var gap := (point - center).dot(normal) - absf(half.dot(normal))
			var along := (point - center).dot(tangent)
			var face_half := absf(half.dot(tangent))
			if gap < min_gap or gap > max_gap or absf(along) > face_half:
				continue
			var top := center.y + half.y
			var cell: Vector2 = material.get_shader_parameter(&"window_cell")
			var base := float(material.get_shader_parameter(&"base_height"))
			var grid := _grid(face_half * 2.0, top, material)
			var column := floori((along + grid.x * cell.x * 0.5) / cell.x)
			var row := roundi((point.y - base) / cell.y)
			if column < 0 or column >= grid.x or row < 1 or row >= grid.y:
				return "fora da grade em %s (coluna %d/%d, linha %d/%d)" % [point, column, grid.x, row, grid.y]
			var side := absf(along - (column + 0.5 - grid.x * 0.5) * cell.x)
			var lift := point.y - (base + row * cell.y)
			var window_fill: Vector2 = material.get_shader_parameter(&"window_fill")
			var placed := false
			if unit:
				placed = _near(side, window_fill.x * cell.x * 0.5 - AC_SIDE_INSET) and _near(lift, AC_LIFT)
			else:
				var lifted := false
				for expected: float in BALCONY_LIFTS:
					lifted = lifted or _near(lift, expected)
				placed = lifted and (_near(side, 0.0) or _near(side, (BALCONY_WIDTH * cell.x - BALCONY_THICK) * 0.5))
			if not placed:
				return "fora do lugar em %s (lado %.3f, altura %.3f)" % [point, side, lift]
			if _inside_building(point + normal * 1.2):
				return "virado para outro prédio em %s" % point
			return ""
	return "longe de qualquer face em %s" % point


func _near(value: float, expected: float) -> bool:
	return absf(value - expected) < PLACE_TOLERANCE


func _inside_building(point: Vector3) -> bool:
	for building: Dictionary in _buildings:
		var offset: Vector3 = (point - building.center).abs()
		var half: Vector3 = building.half
		if offset.x < half.x and offset.y < half.y and offset.z < half.z:
			return true
	return false
