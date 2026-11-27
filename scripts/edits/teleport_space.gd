class_name TeleportSpace
extends RefCounted

## Testa a cápsula inteira no destino. O limite permite encurtar o piscar sem
## atravessar de volta para o lado errado do alvo.
static func destination(body: CharacterBody3D, goal: Vector3, limit: Vector3) -> Vector3:
	if Dimension.is_2d():
		goal = Dimension.project_to_plane(goal)
		limit = Dimension.project_to_plane(limit)
	var shape := body.get_node(^"CollisionShape3D") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	query.transform = shape.global_transform
	var shape_offset := shape.global_position - body.global_position
	var space := body.get_world_3d().direct_space_state
	var distance := goal.distance_to(limit)
	var direction := goal.direction_to(limit)
	for step in range(ceili(distance / 0.25) + 1):
		var point := goal + direction * minf(step * 0.25, distance)
		if distance > 0.01 and point.distance_to(body.global_position) < 0.01:
			return Vector3.INF
		var pose := query.transform
		pose.origin = point + shape_offset
		query.transform = pose
		if space.intersect_shape(query, 1).is_empty():
			return point
		# Uma cápsula apoiada pode tocar o piso dentro da margem do motor.
		pose.origin.y += 0.01
		query.transform = pose
		if space.intersect_shape(query, 1).is_empty():
			return point + Vector3.UP * 0.01
	return Vector3.INF


static func move(body: CharacterBody3D, point: Vector3) -> void:
	if body is EnemyGrunt:
		(body as EnemyGrunt).wall_pin_left = 0.0
	body.global_position = point
	body.velocity = Vector3.ZERO
	body.reset_physics_interpolation()


static func floor_below(body: Node3D, point: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.05, point + Vector3.DOWN * 128.0, 1)
	var hit := body.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.get("position", point)
