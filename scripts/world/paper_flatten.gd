class_name PaperFlatten
extends RefCounted

static var _paper_material: ShaderMaterial


static func flatten(normal: Vector3, thickness: float) -> Basis:
	var keep := 1.0 - thickness
	return Basis(
			Vector3.RIGHT - normal * (keep * normal.x),
			Vector3.UP - normal * (keep * normal.y),
			Vector3.BACK - normal * (keep * normal.z))


## Mesmo traço do herói no Modo Desenho: cores chapadas e contorno de tinta.
static func set_paper(model: Node3D, active: bool) -> void:
	if active and not _paper_material:
		_paper_material = ShaderMaterial.new()
		_paper_material.shader = preload("res://shaders/paper_hero.gdshader")
	for mesh: Node in model.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).material_overlay = _paper_material if active else null
