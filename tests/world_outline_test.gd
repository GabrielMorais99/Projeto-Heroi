extends SceneTree

const SETTINGS: Resource = preload("res://data/world/world_outline.tres")

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _run() -> void:
	var arena := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	var outline := get_first_node_in_group(&"world_outline") as MeshInstance3D
	_check(outline != null and outline == arena.get_node_or_null("WorldOutline"),
			"a arena contém o nó do grupo de contorno")
	if outline == null:
		quit(1)
		return
	_check(outline.get("settings") == SETTINGS, "o contorno usa os dados do cenário")
	var quad := outline.mesh as QuadMesh
	_check(quad != null and quad.size == Vector2(2.0, 2.0), "o quadro mede 2 × 2")
	if quad != null:
		_check_material(outline.get_active_material(0) as ShaderMaterial)
	_check(outline.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			and outline.gi_mode == GeometryInstance3D.GI_MODE_DISABLED,
			"o quadro não projeta sombra nem participa da iluminação global")
	_check(is_equal_approx(outline.extra_cull_margin, 16384.0), "a margem de corte é a máxima")

	var dimension := root.get_node("Dimension")
	var original: bool = SETTINGS.enabled_in_2d
	_check(not original, "o traço vem desligado no 2D")
	dimension.force_layer(0)
	_check(outline.visible, "o traço aparece no Real")
	dimension.force_layer(1)
	_check(not outline.visible, "entrar no 2D esconde o traço")
	dimension.force_layer(0)
	_check(outline.visible, "voltar ao Real restaura o traço")
	SETTINGS.set(&"enabled_in_2d", true)
	dimension.force_layer(1)
	_check(outline.visible, "a opção habilitada mantém o traço na página")
	SETTINGS.set(&"enabled_in_2d", original)
	dimension.force_layer(0)
	quit(1 if _failed else 0)


func _check_material(material: ShaderMaterial) -> void:
	_check(material != null and material.shader != null
			and material.shader.resource_path == "res://shaders/world_outline.gdshader",
			"o material usa o shader de contorno do cenário")
	if material == null or material.shader == null:
		return
	_check(material.render_priority == Material.RENDER_PRIORITY_MIN,
			"o quadro é desenhado antes dos demais transparentes")
	for key: StringName in [&"line_color", &"silhouette_line_color", &"opacity",
			&"width_near_px", &"width_far_px", &"width_near_distance", &"width_far_distance",
			&"reference_height", &"fade_begin", &"fade_end", &"depth_sensitivity",
			&"ortho_depth_threshold", &"crease_angle_deg"]:
		_check(material.get_shader_parameter(key) == SETTINGS.get(key),
				"o uniform %s corresponde aos dados" % key)
	for token: String in ["hint_depth_texture", "hint_normal_roughness_texture", "INV_PROJECTION_MATRIX"]:
		_check(material.shader.code.contains(token), "o shader usa %s" % token)
