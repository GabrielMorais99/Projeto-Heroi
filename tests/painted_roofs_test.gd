extends SceneTree

const CITY_SCENE := "res://scenes/world/hero_city.tscn"
const PAINTED_SHADER := "res://shaders/painted_surface.gdshader"
const BUILDING_SHADER := "res://shaders/building.gdshader"
const CONCRETE: int = 3
const ROOF_TOKENS: Array[String] = ["roof_tile", "roof_puddle_amount", "roof_edge_dirt"]

var _failed: bool = false


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	_check(false, "o teste dos telhados e muros excedeu 60 s")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _run() -> void:
	var city := (load(CITY_SCENE) as PackedScene).instantiate()
	root.add_child(city)

	_check_concrete(city.find_children("Parapet*", "MeshInstance3D", true, false), "mureta do telhado")
	_check_concrete(city.find_children("RoofHouse*", "MeshInstance3D", true, false), "casa de máquinas")
	var walls: Array[Node] = []
	var copings: Array[Node] = []
	var solid := true
	for poster_wall: Node in city.find_children("PosterWall*", "Node3D", true, false):
		var wall := poster_wall.get_node_or_null("Wall")
		walls.append(wall)
		copings.append(poster_wall.get_node_or_null("Coping"))
		solid = solid and poster_wall.get_node_or_null("WallBody") is StaticBody3D
	_check_concrete(walls, "muro de cartazes")
	_check_concrete(copings, "capa do muro de cartazes")
	_check(walls.size() > 0 and solid, "o muro de cartazes continua sólido (%d)" % walls.size())
	_check_concrete(city.find_children("ConcreteFooting*", "MeshInstance3D", true, false), "sapata da Torre do Sinal")

	# A mureta é uma borda: quatro peças por telhado de quarteirão, nenhuma cobrindo a laje,
	# que juntas formam o anel de 0,3 m em volta do prédio, de topo − 0,05 a topo + 0,55.
	var lots := city.get_node("Blocks").get_children()
	var rims_ok := true
	var solid_ok := true
	var lots_with_roof := 0
	for lot: Node in lots:
		var building := lot.get_node_or_null("Building") as MeshInstance3D
		if building == null:
			continue
		lots_with_roof += 1
		var rims := lot.find_children("Parapet*", "MeshInstance3D", false, false)
		var covers := false
		var bounds := AABB()
		var area := 0.0
		for index: int in rims.size():
			var rim := rims[index] as Node3D
			var box := AABB(rim.position - rim.scale * 0.5, rim.scale)
			bounds = box if index == 0 else bounds.merge(box)
			area += rim.scale.x * rim.scale.z
			covers = covers or (rim.scale.x > 1.0 and rim.scale.z > 1.0)
		var body := AABB(building.position - building.scale * 0.5, building.scale)
		var top := body.end.y
		var outer := Vector2(body.size.x + 0.3, body.size.z + 0.3)
		var ring := outer.x * outer.y - (outer.x - 0.6) * (outer.y - 0.6)
		var fits := bounds.position.distance_to(Vector3(body.position.x - 0.15, top - 0.05, body.position.z - 0.15)) < 0.01 				and bounds.end.distance_to(Vector3(body.end.x + 0.15, top + 0.55, body.end.z + 0.15)) < 0.01
		rims_ok = rims_ok and rims.size() == 4 and not covers and fits and absf(area - ring) < 0.01
		# Mureta sólida: cada peça tem um corpo com a mesma caixa.
		var bodies := lot.find_children("ParapetBody*", "StaticBody3D", false, false)
		var matched := 0
		for rim: Node in rims:
			for rim_body: Node in bodies:
				var shape := (rim_body.get_child(0) as CollisionShape3D).shape as BoxShape3D if rim_body.get_child_count() > 0 else null
				if (shape and (rim_body as Node3D).position.distance_to((rim as Node3D).position) < 1e-3
						and shape.size.distance_to((rim as Node3D).scale) < 1e-3):
					matched += 1
					break
		solid_ok = solid_ok and bodies.size() == 4 and matched == 4
	_check(lots_with_roof > 0 and rims_ok, "a mureta de cada quarteirão é anel de 4 peças em volta do prédio e deixa a laje à mostra (%d)" % lots_with_roof)
	_check(lots_with_roof > 0 and solid_ok, "a mureta é sólida: cada peça tem corpo com a mesma caixa (%d)" % lots_with_roof)

	var code := (load(BUILDING_SHADER) as Shader).code
	var wall_branch := code.find("if (abs(normal.y) < 0.5)")
	var roof_branch := code.find("} else if (normal.y > 0.5) {")
	var roof_body := code.substr(roof_branch, code.find("
	}
", roof_branch) - roof_branch) if roof_branch > 0 else ""
	for token: String in ROOF_TOKENS:
		_check(roof_body.contains(token), "o ramo do telhado usa %s" % token)
	var derivative := code.find("vec2 roof_pixel = max(fwidth(roof_point)")
	_check(wall_branch > 0 and derivative > 0 and derivative < wall_branch and roof_body.contains("roof_pixel")
			and not roof_body.contains("fwidth") and not roof_body.contains("dFd"),
			"a derivada da laje é tirada antes dos desvios e o ramo do telhado só usa roof_pixel")

	city.free()
	quit(1 if _failed else 0)


func _check_concrete(nodes: Array, label: String) -> void:
	var good := 0
	for node: Variant in nodes:
		var mesh := node as MeshInstance3D
		var material := mesh.material_override as ShaderMaterial if mesh else null
		if material and material.shader and material.shader.resource_path == PAINTED_SHADER \
				and int(material.get_shader_parameter(&"surface")) == CONCRETE:
			good += 1
	_check(nodes.size() > 0 and good == nodes.size(), "%s é concreto pintado (%d/%d)" % [label, good, nodes.size()])
