class_name WorldOutline extends MeshInstance3D

@export var settings: OutlineSettings


func _ready() -> void:
	if settings == null:
		settings = OutlineSettings.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/world_outline.gdshader")
	material.render_priority = Material.RENDER_PRIORITY_MIN
	material.set_shader_parameter(&"line_color", settings.line_color)
	material.set_shader_parameter(&"silhouette_line_color", settings.silhouette_line_color)
	material.set_shader_parameter(&"opacity", settings.opacity)
	material.set_shader_parameter(&"width_near_px", settings.width_near_px)
	material.set_shader_parameter(&"width_far_px", settings.width_far_px)
	material.set_shader_parameter(&"width_near_distance", settings.width_near_distance)
	material.set_shader_parameter(&"width_far_distance", settings.width_far_distance)
	material.set_shader_parameter(&"reference_height", settings.reference_height)
	material.set_shader_parameter(&"fade_begin", settings.fade_begin)
	material.set_shader_parameter(&"fade_end", settings.fade_end)
	material.set_shader_parameter(&"depth_sensitivity", settings.depth_sensitivity)
	material.set_shader_parameter(&"ortho_depth_threshold", settings.ortho_depth_threshold)
	material.set_shader_parameter(&"crease_angle_deg", settings.crease_angle_deg)
	quad.material = material
	mesh = quad
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	extra_cull_margin = 16384.0
	custom_aabb = AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0)
	add_to_group(&"world_outline")
	Dimension.dimension_changed.connect(_update_visibility)
	_update_visibility(Dimension.mode)


func _update_visibility(_mode: int) -> void:
	visible = settings.enabled_in_2d or not Dimension.is_2d()
