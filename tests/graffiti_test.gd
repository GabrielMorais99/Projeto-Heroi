extends SceneTree

# Tarefa 041: pôsteres rasgados nas colunas e muros de cartazes, e grafite nos
# vãos de fundos, nas casas de máquinas e no avesso dos cenários d'Os Fundos.

const CITY_SCENE := "res://scenes/world/hero_city.tscn"
const TORN_SHADER := "res://shaders/torn_poster.gdshader"
const GRAFFITI_SHADER := "res://shaders/graffiti.gdshader"
# Nós da cidade sem contar Tear e Graffiti: 6175 antes da tarefa (depois da 039),
# mais 64 do corpo sólido das 32 peças de mureta, menos 1 da tarefa 048 (o anúncio
# "AO VIVO" da praça oeste, com Screen e Text, virou o LiveScreen, com Feed).
const NODES_BEFORE: int = 6238

var _failed: bool = false


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	_check(false, "o teste do grafite excedeu 60 s")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _run() -> void:
	var city := (load(CITY_SCENE) as PackedScene).instantiate()
	# Contado antes de entrar na árvore: os pegáveis criam filhos no _ready.
	var others := 0
	var stack: Array[Node] = [city]
	while stack.size() > 0:
		var node: Node = stack.pop_back()
		var name := String(node.name)
		if not name.begins_with("Tear") and not name.begins_with("Graffiti"):
			others += 1
		stack.append_array(node.get_children())
	_check(others == NODES_BEFORE, "o resto da cidade não mudou (%d nós, antes %d)" % [others, NODES_BEFORE])
	root.add_child(city)

	_check_tears(city)
	_check_graffiti(city)
	_check_shaders()

	city.free()
	quit(1 if _failed else 0)


func _uses(node: Node, shader_path: String) -> bool:
	var mesh := node as MeshInstance3D
	var material := mesh.material_override as ShaderMaterial if mesh else null
	return material != null and material.shader != null and material.shader.resource_path == shader_path \
			and mesh.mesh is QuadMesh and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _check_tears(city: Node) -> void:
	var tears := city.find_children("Tear*", "MeshInstance3D", true, false)
	var good := 0
	for tear: Node in tears:
		var print_face := tear.get_parent() as Node3D
		var paper := print_face.get_node_or_null("Paper") as Node3D if print_face else null
		var text := print_face.get_node_or_null("Text") as Node3D if print_face else null
		var scale := (tear as Node3D).scale
		if _uses(tear, TORN_SHADER) and String(print_face.name).begins_with("Print") and paper and text \
				and absf(scale.x - paper.scale.x) < 1e-4 and absf(scale.y - paper.scale.y) < 1e-4 \
				and (tear as Node3D).position.z > text.position.z:
			good += 1
	_check(tears.size() > 0 and good == tears.size(),
			"todo Tear é quad de rasgo do tamanho do papel, na frente do texto, sem sombra (%d/%d)" % [good, tears.size()])

	var column_prints := 0
	var column_tears := 0
	var wall_tears := 0
	var stand_tears := 0
	for print_face: Node in city.find_children("Print*", "Node3D", true, false):
		var holder := String(print_face.get_parent().name)
		var torn := print_face.get_node_or_null("Tear") != null
		if holder.begins_with("PosterPanel"):
			column_prints += 1
			column_tears += int(torn)
		elif holder.begins_with("PosterWall"):
			wall_tears += int(torn)
		elif holder.begins_with("Newsstand"):
			stand_tears += int(torn)
	var share := float(column_tears) / maxf(column_prints, 1.0)
	_check(column_prints > 0 and share >= 0.25 and share <= 0.45,
			"as colunas têm entre 25%% e 45%% dos cartazes rasgados (%d/%d)" % [column_tears, column_prints])
	_check(wall_tears > 0 and stand_tears == 0,
			"os muros de cartazes têm rasgos e as bancas não (%d, %d)" % [wall_tears, stand_tears])


func _check_graffiti(city: Node) -> void:
	var pieces := city.find_children("Graffiti*", "MeshInstance3D", true, false)
	var shaded := 0
	var backs := 0
	var backs_ok := 0
	var houses := 0
	var sets_ok := 0
	var per_set := {}
	for node: Node in pieces:
		var graffiti := node as MeshInstance3D
		var material := graffiti.material_override as ShaderMaterial
		if _uses(graffiti, GRAFFITI_SHADER) and int(material.get_shader_parameter(&"kind")) in [0, 1]:
			shaded += 1
		var holder := String(graffiti.get_parent().name)
		if holder.begins_with("Slot"):
			backs += 1
			backs_ok += int(_clear_of_back_parts(graffiti))
		elif graffiti.get_parent().has_node("RoofHouse") and _on_roof_house(graffiti):
			houses += 1
		elif holder.begins_with("FalseFront"):
			per_set[graffiti.get_parent()] = int(per_set.get(graffiti.get_parent(), 0)) + 1
			sets_ok += int(_on_set_back(graffiti))
	_check(pieces.size() > 0 and shaded == pieces.size(),
			"todo Graffiti é quad do graffiti.gdshader com kind 0 ou 1, sem sombra (%d/%d)" % [shaded, pieces.size()])
	_check(backs > 0 and backs_ok == backs,
			"o grafite dos fundos fica rente à parede e não cruza porta, ar-condicionado, cano, janelinha, caixa nem pegável (%d/%d)" % [backs_ok, backs])
	_check(houses == city.find_children("RoofHouse*", "MeshInstance3D", true, false).size() and houses > 0,
			"cada casa de máquinas tem um grafite colado numa face (%d)" % houses)
	var fronts := city.find_children("FalseFront*", "Node3D", true, false)
	var one_each := per_set.size() == fronts.size()
	for count: int in per_set.values():
		one_each = one_each and count == 1
	_check(fronts.size() > 0 and one_each and sets_ok == fronts.size(),
			"cada cenário falso tem um grafite no avesso, num vão lateral (%d/%d)" % [sets_ok, fronts.size()])


# Retângulo do quad (no plano da parede do vão) contra as peças do mesmo vão.
func _clear_of_back_parts(graffiti: MeshInstance3D) -> bool:
	var at := graffiti.position
	var half := Vector2(graffiti.scale.x, graffiti.scale.y) * 0.5
	if at.z < 0.005 or at.z > 0.03 or graffiti.rotation.length() > 1e-4:
		return false
	var rect := Rect2(Vector2(at.x, at.y) - half, half * 2.0)
	var slot := graffiti.get_parent()
	for part_name: String in ["ServiceDoor", "AirUnit", "Pipe"]:
		if slot.get_node_or_null(part_name) == null:
			return false
	for part_name: String in ["ServiceDoor", "AirUnit", "Pipe", "LitWindow", "Crate"]:
		var part := slot.get_node_or_null(part_name) as Node3D
		if part == null:
			continue
		var part_rect := Rect2(Vector2(part.position.x, part.position.y) - Vector2(part.scale.x, part.scale.y) * 0.5,
				Vector2(part.scale.x, part.scale.y))
		if rect.intersects(part_rect):
			return false
	# Pegável: objeto pequeno no chão (até 0,8 m de altura).
	var pickup := slot.get_node_or_null("Pickup") as Node3D
	if pickup and rect.intersects(Rect2(pickup.position.x - 0.4, 0.0, 0.8, 0.8)):
		return false
	return true


# Avesso do cenário falso: vão lateral entre os montantes, virado para trás, colado ao compensado.
func _on_set_back(graffiti: MeshInstance3D) -> bool:
	var at := graffiti.position
	var normal := graffiti.basis.z.normalized()
	var material := graffiti.material_override as ShaderMaterial
	return (absf(absf(at.x) - 2.24) < 1e-3 and absf(at.z + 0.165) < 1e-3 and normal.distance_to(Vector3.FORWARD) < 1e-3
			and absf(at.x) - graffiti.scale.x * 0.5 > 1.2 and absf(at.x) + graffiti.scale.x * 0.5 < 3.27
			and material != null and int(material.get_shader_parameter(&"kind")) in [0, 1])


# O quad fica 0,015 m fora de uma face da casa de máquinas e dentro dela.
func _on_roof_house(graffiti: MeshInstance3D) -> bool:
	var house := graffiti.get_parent().get_node_or_null("RoofHouse") as Node3D
	if house == null:
		return false
	var normal := graffiti.basis.z.normalized()
	var offset := graffiti.position - house.position
	var depth := absf(normal.dot(house.scale)) * 0.5
	var along := normal.cross(Vector3.UP).normalized()
	var width := absf(along.dot(house.scale))
	var material := graffiti.material_override as ShaderMaterial
	var bottom := graffiti.position.y - graffiti.scale.y * 0.5
	return (absf(offset.dot(normal) - depth - 0.015) < 1e-3 and graffiti.scale.x <= width - 0.99
			and absf(offset.dot(along)) < 1e-3 and absf(bottom - (house.position.y - house.scale.y * 0.5 + 0.5)) < 1e-3
			and material != null and int(material.get_shader_parameter(&"kind")) == 0)


func _check_shaders() -> void:
	for path: String in [TORN_SHADER, GRAFFITI_SHADER]:
		var code := (load(path) as Shader).code
		var silhouette := code.find("if (silhouette_mode > 0.5) {")
		var name := path.get_file()
		var block := code.substr(silhouette, code.find("}", silhouette) - silhouette) if silhouette > 0 else ""
		_check(block.contains("discard;"), "%s descarta na Silhueta" % name)
		var derivative := false
		for line: String in code.split("\n"):
			var stripped := line.strip_edges()
			derivative = derivative or (not stripped.begins_with("//") and stripped.contains("fwidth("))
		_check(derivative and code.contains("void light()"), "%s filtra por fwidth e tem luz própria" % name)
