class_name TeleportMarker
extends MeshInstance3D

## O mesmo anel indica o ponto de cola (tracejado) e a marca de retorno (pulsante).
func setup(dashed_ring: bool) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.1, 0.95, 1.0)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := ImmediateMesh.new()
	ring.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for i in 48:
		if dashed_ring and i % 4 == 3:
			continue
		var a := Vector3(cos(TAU * i / 48.0), 0.0, sin(TAU * i / 48.0))
		var b := Vector3(cos(TAU * (i + 1) / 48.0), 0.0, sin(TAU * (i + 1) / 48.0))
		for vertex: Vector3 in [a * 0.52, a * 0.60, b * 0.60, a * 0.52, b * 0.60, b * 0.52]:
			ring.surface_add_vertex(vertex)
	ring.surface_end()
	mesh = ring
	if not dashed_ring:
		var pulse := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		pulse.tween_property(self, ^"scale", Vector3.ONE * 1.15, 0.55)
		pulse.tween_property(self, ^"scale", Vector3.ONE, 0.55)


func aim_at(point: Vector3, normal: Vector3) -> void:
	var tangent := Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.BACK
	var z := tangent.cross(normal).normalized()
	global_transform = Transform3D(Basis(normal.cross(z), normal, z), point + normal * 0.025)
