class_name SteppedVisual
extends Node

@export var visual: Node3D
@export_range(1.0, 60.0) var fps: float = 12.0
@export var highlight: bool = false

@onready var _pivot: Node3D = visual.get_parent_node_3d()
@onready var _local_pose: Transform3D = visual.transform
@onready var _interpolation_mode := visual.physics_interpolation_mode
@onready var _plane := get_parent().get_node_or_null(^"PlaneLock") as PlaneLock

var _elapsed: float = 0.0


func _ready() -> void:
	if highlight:
		highlight_model(visual)
	visual.visibility_changed.connect(_on_visibility_changed)


static func highlight_model(model: Node3D) -> void:
	if model is GeometryInstance3D:
		(model as GeometryInstance3D).set_instance_shader_parameter(&"highlight", 1.0)
	for child: Node in model.find_children("*", "GeometryInstance3D", true, false):
		(child as GeometryInstance3D).set_instance_shader_parameter(&"highlight", 1.0)


func _process(delta: float) -> void:
	# Exilado em outra dimensão: a PlaneLock deita e congela o modelo; não mexer nele.
	if _plane and _plane.is_exiled():
		return
	var stepped := _plane.on_plane if _plane else Dimension.is_2d()
	if not stepped:
		if visual.top_level:
			visual.top_level = false
			visual.transform = _local_pose
			visual.physics_interpolation_mode = _interpolation_mode
			visual.reset_physics_interpolation()
		return

	if visual.top_level:
		_elapsed += delta
		var period := 1.0 / fps
		if _elapsed < period:
			return
		_elapsed = fmod(_elapsed, period)
	else:
		visual.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		visual.top_level = true
		_elapsed = 0.0
	visual.global_transform = _pivot.get_global_transform_interpolated() * _local_pose


func _on_visibility_changed() -> void:
	# Ao reaparecer, o Intruso já deve ser desenhado na posição do novo rasgo.
	if visual.is_visible_in_tree():
		_elapsed = 1.0 / fps
