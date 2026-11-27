class_name Projectile
extends Area3D

signal attack_hit(attack: AttackData, target: Hurtbox)

const GROUND_CLEARANCE: float = 0.03
const MIN_FLOOR_NORMAL_Y: float = cos(PI / 4.0)

var data: ProjectileData
var layer: int
var _direction: Vector3
var _life_left: float
var _freeze_left: float
var _world_cast: ShapeCast3D
var _hit_targets: Dictionary[int, bool]


func launch(origin: Vector3, direction: Vector3, source_layer: int, config: ProjectileData,
		hit_targets: Dictionary[int, bool] = {}, spawn_offset: float = 0.0) -> void:
	data = config
	layer = source_layer
	_direction = direction.normalized()
	_life_left = data.lifetime
	_hit_targets = hit_targets
	top_level = true
	global_position = origin
	look_at(origin + _direction)
	collision_layer = 0
	collision_mask = 4
	monitorable = false
	var shape := BoxShape3D.new()
	shape.size = data.size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)
	_world_cast = ShapeCast3D.new()
	_world_cast.shape = shape
	_world_cast.collision_mask = 1
	_world_cast.enabled = false
	add_child(_world_cast)
	var box := BoxMesh.new()
	box.size = data.size
	box.material = preload("res://data/materials/windup.tres")
	var visual := MeshInstance3D.new()
	visual.mesh = box
	SteppedVisual.highlight_model(visual)
	add_child(visual)
	area_entered.connect(_on_area_entered)
	Dimension.layer_changed.connect(_on_layer_changed)
	var player := get_tree().get_first_node_in_group(&"player") as PlayerController
	if player:
		player.edits.edit_cast.connect(_on_edit_cast.bind(player))
	_advance(spawn_offset)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if _freeze_left > 0.0:
		_freeze_left = maxf(0.0, _freeze_left - delta)
		if _freeze_left == 0.0:
			set_deferred(&"monitoring", true)
		return
	_advance(data.speed * delta)
	_life_left -= delta
	if _life_left <= 0.0:
		queue_free()


func _advance(distance: float) -> void:
	var next := global_position + _direction * distance
	var ray := PhysicsRayQueryParameters3D.create(next, next + Vector3.DOWN * 1.5, 1)
	ray.hit_from_inside = true
	var floor_hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if floor_hit.is_empty() or floor_hit.normal.y < MIN_FLOOR_NORMAL_Y:
		queue_free()
		return
	next.y = floor_hit.position.y + data.size.y * 0.5 + GROUND_CLEARANCE
	_world_cast.target_position = to_local(next)
	_world_cast.force_shapecast_update()
	for index: int in _world_cast.get_collision_count():
		if _world_cast.get_collision_normal(index).y < MIN_FLOOR_NORMAL_Y:
			queue_free()
			return
	global_position = next


func _on_edit_cast(edit: RealityEdit, player: PlayerController) -> void:
	var pause := edit as PauseEdit
	if pause and layer == Dimension.layer and global_position.distance_to(player.global_position) <= pause.radius:
		_freeze_left = pause.duration
		set_deferred(&"monitoring", false)


func _on_layer_changed(_new_layer: int, _previous_layer: int) -> void:
	queue_free()


func _on_area_entered(area: Area3D) -> void:
	var target := area as Hurtbox
	if is_queued_for_deletion() or _freeze_left > 0.0 or not target or target.layer != layer:
		return
	var target_id := target.get_instance_id()
	if _hit_targets.has(target_id):
		return
	_hit_targets[target_id] = true
	var attack := data.attack
	var hit := HitData.new()
	hit.attacker = self
	hit.layer = layer
	hit.attack = attack
	hit.damage = attack.damage
	hit.hitstun = attack.hitstun_frames / AttackRunner.FRAMES_PER_SECOND
	hit.knockback_world = global_basis * Vector3(attack.knockback.x, attack.knockback.y, -attack.knockback.z)
	if target.receive_hit(hit):
		attack_hit.emit(attack, target)
	queue_free()
