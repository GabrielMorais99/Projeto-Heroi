class_name PlaneLock
extends Node

const MIN_PLAYER_DISTANCE: float = 1.2

var on_plane: bool = false

@onready var _body := get_parent() as CharacterBody3D
@onready var _hurtbox: Hurtbox = _body.get_node("Hurtbox")


func _ready() -> void:
	Dimension.dimension_changed.connect(_on_dimension_changed)
	_on_dimension_changed(Dimension.mode)


func constrain_velocity(v: Vector3) -> Vector3:
	if on_plane:
		return Dimension.plane_axis * v.dot(Dimension.plane_axis) + Vector3.UP * v.y
	return v


func correct_drift() -> void:
	if on_plane:
		_body.global_position = Dimension.project_to_plane(_body.global_position)


func _on_dimension_changed(new_mode: Dimension.Mode) -> void:
	var projected := Dimension.project_to_plane(_body.global_position)
	on_plane = new_mode == Dimension.Mode.TWO_D and _body.global_position.distance_to(projected) <= 6.0
	_hurtbox.monitorable = new_mode == Dimension.Mode.THREE_D or on_plane
	if on_plane:
		var player := get_tree().get_first_node_in_group(&"player") as PlayerController
		if player:
			var axis := Dimension.plane_axis
			var along := (projected - player.global_position).dot(axis)
			if absf(along) < MIN_PLAYER_DISTANCE:
				var side := signf(along)
				if side == 0.0:
					side = -1.0 if player.facing_direction.dot(axis) < 0.0 else 1.0
				projected += axis * (side * MIN_PLAYER_DISTANCE - along)
		_body.global_position = projected
		_body.velocity = constrain_velocity(_body.velocity)
		_body.reset_physics_interpolation()
