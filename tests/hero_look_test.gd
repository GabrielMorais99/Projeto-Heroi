extends SceneTree

# Tarefa 049: terno branco de nº 1 pintado e sombra dura de anime no herói.

const PLAYER_SCENE := "res://scenes/player/player.tscn"
const TEXTURES := "res://assets/textures/hero/"
const SUITS: Array[String] = ["Tops_01_CLOTH_01", "Tops_01_CLOTH_02", "Bottoms_01_CLOTH", "Shoes_01_CLOTH", "Body_00_SKIN"]

var _failed: bool = false


func _initialize() -> void:
	create_timer(30.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	_check(false, "o teste do visual do herói excedeu 30 s")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _run() -> void:
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate()
	root.add_child(player)
	await process_frame
	var look := player.get_node_or_null("Visual/Model/HeroLook") as HeroLook
	var visual := player.get_node_or_null("Visual/Model/Hero")
	_check(look != null and visual != null and look.get_index() < visual.get_index(),
			"HeroLook fica antes do HeroVisual (roda primeiro)")

	var materials := _materials(visual)
	var suits_ok := 0
	var toony_ok := 0
	var outline_ok := true
	var face_clean := true
	var face_lit := true
	var hair_shine := false
	for material: ShaderMaterial in materials:
		var name := material.resource_name
		toony_ok += int(float(material.get_shader_parameter(&"_ShadeToony")) >= 0.9)
		for suit: String in SUITS:
			if name.contains(suit) and _painted(material, &"_MainTex", "_base.png") \
					and _painted(material, &"_ShadeTexture", "_shade.png"):
				suits_ok += 1
		var outline := material.next_pass as ShaderMaterial
		if name.contains("_EYE") or name.contains("_FACE"):
			face_clean = face_clean and outline == null
			face_lit = face_lit and float(material.get_shader_parameter(&"_ShadeShift")) <= -0.99
		elif outline:
			var minimum := 0.2 if name.contains("_HAIR") else 0.3
			outline_ok = outline_ok and float(outline.get_shader_parameter(&"_OutlineWidth")) >= minimum
		if name.contains("_HAIR"):
			hair_shine = material.get_shader_parameter(&"_SphereAdd") is Texture2D
	_check(materials.size() > 0 and toony_ok == materials.size(),
			"todo material MToon do herói tem sombra dura, _ShadeToony ≥ 0,9 (%d/%d)" % [toony_ok, materials.size()])
	_check(suits_ok == SUITS.size(), "jaqueta, forro, calça, tênis e camiseta usam o traje pintado (%d/%d)" % [suits_ok, SUITS.size()])
	_check(outline_ok, "contorno de nanquim: ≥ 3 mm na roupa e na pele, ≥ 2 mm no cabelo")
	_check(face_clean, "olhos, boca, cílios e sobrancelha continuam sem contorno")
	_check(face_lit, "olhos, boca, cílios e sobrancelha ficam sempre no claro (sem sombra dura cortando)")
	_check(hair_shine, "o cabelo tem o brilho em faixa (_SphereAdd)")

	# O cabelo branco nasce na primeira transformação, copiando o material do cabelo.
	visual.call(&"set_transformed", true)
	await create_timer(1.0).timeout
	var white := visual.get("_white_hair") as ShaderMaterial
	_check(white != null and float(white.get_shader_parameter(&"_ShadeToony")) >= 0.9
			and white.get_shader_parameter(&"_SphereAdd") is Texture2D,
			"o cabelo branco da transformação nasce com a sombra dura e o brilho em faixa")

	# Idempotente: aplicar de novo não muda nenhum parâmetro.
	var before := _snapshot(materials)
	var again := look.model_scene.instantiate()
	look.apply(again)
	again.free()
	_check(_snapshot(materials) == before, "aplicar o HeroLook de novo não muda nada")

	player.free()
	quit(1 if _failed else 0)


func _materials(visual: Node) -> Array[ShaderMaterial]:
	var found: Array[ShaderMaterial] = []
	if visual == null:
		return found
	for node: Node in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for index: int in mesh.get_surface_count():
			var material := mesh.surface_get_material(index)
			if HeroLook.is_mtoon(material) and not found.has(material):
				found.append(material)
	return found


func _painted(material: ShaderMaterial, parameter: StringName, suffix: String) -> bool:
	var texture := material.get_shader_parameter(parameter) as Texture2D
	if texture == null:
		return false
	# Com tela, a textura vem refeita com mipmaps e guarda o caminho na meta.
	var path: String = texture.get_meta(&"source_path", texture.resource_path)
	return path.begins_with(TEXTURES) and path.ends_with(suffix)


func _snapshot(materials: Array[ShaderMaterial]) -> String:
	var lines: PackedStringArray = []
	for material: ShaderMaterial in materials:
		for parameter: StringName in [&"_MainTex", &"_ShadeTexture", &"_ShadeColor", &"_ShadeToony", &"_ShadeShift",
				&"_RimColor", &"_SphereAdd", &"_MatcapColor"]:
			lines.append("%s %s %s" % [material.resource_name, parameter, material.get_shader_parameter(parameter)])
		var outline := material.next_pass as ShaderMaterial
		if outline:
			lines.append("%s outline %s" % [material.resource_name, outline.get_shader_parameter(&"_OutlineWidth")])
	return "\n".join(lines)
