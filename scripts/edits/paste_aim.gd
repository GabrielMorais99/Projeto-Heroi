class_name PasteAim
extends Node

signal applied

var player: PlayerController
var edit: TeleportEdit
var _targets: Array[EditTarget] = []
var _owned_freezes: Array[EditTarget] = []
var _physics_enabled: Dictionary[EditTarget, bool] = {}
var _highlights: Dictionary[GeometryInstance3D, Variant] = {}
var _overlays: Dictionary[GeometryInstance3D, Material] = {}
var _marker: TeleportMarker
var _deadline: int
var _confirm := false
var _cancel := false
var _point: Vector3
var _normal := Vector3.UP
var _hit_enemy: EnemyGrunt


func start(caster: PlayerController, power: TeleportEdit, targets: Array[EditTarget]) -> void:
	player = caster
	edit = power
	_targets = targets
	var outline := ShaderMaterial.new()
	outline.shader = preload("res://shaders/outline.gdshader")
	outline.set_shader_parameter(&"outline_color", Color(0.1, 0.95, 1.0))
	outline.set_shader_parameter(&"outline_width", 0.045)
	for target in _targets:
		_physics_enabled[target] = target.body.is_physics_processing()
		target.body.set_physics_process(false)
		if not target.frozen:
			target.freeze(edit.aim_seconds + 1.0)
			_owned_freezes.append(target)
		for child in target.body.find_children("*", "GeometryInstance3D", true, false):
			var geometry := child as GeometryInstance3D
			_highlights[geometry] = geometry.get_instance_shader_parameter(&"highlight")
			_overlays[geometry] = geometry.material_overlay
			geometry.material_overlay = outline
		SteppedVisual.highlight_model(target.body)
	_marker = TeleportMarker.new()
	add_child(_marker)
	_marker.setup(true)
	_deadline = Time.get_ticks_msec() + roundi(edit.aim_seconds * 1000.0)
	TimeControl.set_slowmo(0.2)
	_update_marker()


func read_input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"dimension_shift"):
		_cancel = true
	elif event.is_action_pressed(&"edit_cast") or event.is_action_pressed(&"attack_light"):
		_confirm = true
	else:
		return false
	return true


func update_aim() -> void:
	if _cancel or Input.is_action_just_pressed(&"dimension_shift") or not _has_target():
		cancel()
		return
	_update_marker()
	if _confirm or Time.get_ticks_msec() >= _deadline \
			or Input.is_action_just_pressed(&"edit_cast") or Input.is_action_just_pressed(&"attack_light"):
		paste_at(_point, _normal, _hit_enemy)


func holds(target: EditTarget) -> bool:
	return target in _targets


func _has_target() -> bool:
	for i in _targets.size():
		if is_instance_valid(_targets[i]) and edit.available(_targets[i]):
			return true
	return false


func _update_marker() -> void:
	var camera := player.get_viewport().get_camera_3d()
	if not camera:
		cancel()
		return
	var center := camera.get_viewport().get_visible_rect().get_center()
	var origin := camera.project_ray_origin(center)
	var end := origin + camera.project_ray_normal(center) * edit.aim_range
	var ray := PhysicsRayQueryParameters3D.create(origin, end, 1 | 2)
	ray.collide_with_areas = true
	var excluded: Array[RID] = []
	for node in get_tree().get_nodes_in_group(&"edit_targets"):
		var target := node as EditTarget
		if target in _targets or not target.body is EnemyGrunt or not edit.available(target):
			var hurtbox := target.body.get_node(^"Hurtbox") as Area3D
			excluded.append(hurtbox.get_rid())
	ray.exclude = excluded
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	_point = hit.get("position", end)
	_normal = hit.get("normal", Vector3.UP)
	var area := hit.get("collider") as Hurtbox
	_hit_enemy = area.get_parent() as EnemyGrunt if area else null
	# Mirando o céu (sem acerto) ou no 2D (o raio lateral bate no fundo do cenário):
	# cola no chão logo abaixo do ponto, nunca no ar nem numa "parede" de fundo.
	if not _hit_enemy and (hit.is_empty() or Dimension.is_2d()):
		if Dimension.is_2d():
			_point = Dimension.project_to_plane(_point)
		_point = TeleportSpace.floor_below(player, _point)
		_normal = Vector3.UP
	elif Dimension.is_2d():
		_point = Dimension.project_to_plane(_point)
	_marker.aim_at(_point, _normal)


func paste_at(point: Vector3, normal: Vector3, hit_enemy: EnemyGrunt = null) -> void:
	if player.paste_aim != self:
		return
	var wall := absf(normal.y) < 0.3 and not hit_enemy
	var across := Dimension.plane_axis if Dimension.is_2d() else player.get_viewport().get_camera_3d().global_basis.x
	if wall and not Dimension.is_2d():
		across = Vector3.UP.cross(normal).normalized()
	var center := point + Vector3.UP * edit.drop_height
	if hit_enemy:
		var shape := hit_enemy.get_node(^"CollisionShape3D") as CollisionShape3D
		center = hit_enemy.global_position + Vector3.UP * (shape.shape as CapsuleShape3D).height
	var moved := false
	var posters: Array[EnemyGrunt] = []
	for i in _targets.size():
		if not is_instance_valid(_targets[i]):
			continue
		var target := _targets[i]
		if not edit.available(target):
			continue
		var offset := across * (i - (_targets.size() - 1) * 0.5) * edit.spacing
		var goal := center + offset
		if wall:
			var shape := target.body.get_node(^"CollisionShape3D") as CollisionShape3D
			var capsule := shape.shape as CapsuleShape3D
			var surface := point + offset + normal * (capsule.radius + 0.03)
			goal = TeleportSpace.floor_below(target.body, surface) + Vector3.UP * edit.wall_height
		var spot := TeleportSpace.destination(target.body, goal, target.body.global_position)
		if not spot.is_finite():
			continue
		if not moved:
			player.dashed.emit()
			moved = true
		_release_freeze(target)
		TeleportSpace.move(target.body, spot)
		if wall and target.body is EnemyGrunt:
			posters.append(target.body as EnemyGrunt)
		else:
			_apply_impact(target, hit_enemy != null)
	if moved:
		player.dash_ended.emit()
		if hit_enemy:
			hit_enemy.take_teleport_impact(edit.impact_damage, edit.impact_stun)
	cancel()
	# Só depois do cancel(): o _restore() devolve o material_overlay da mira e apagaria o
	# papel do cartaz. Quem não colou (sem parede atrás, armadura) só fica atordoado e cai.
	for enemy in posters:
		if is_instance_valid(enemy) and not enemy.pin_to_wall(normal, enemy.stats.poster_duration):
			enemy.stun(edit.ground_stun)
	if moved:
		applied.emit()


func _apply_impact(target: EditTarget, on_enemy: bool) -> void:
	var enemy := target.body as EnemyGrunt
	if not enemy:
		return
	if on_enemy:
		enemy.take_teleport_impact(edit.impact_damage, edit.impact_stun)
	else:
		enemy.stun(edit.ground_stun)


func _release_freeze(target: EditTarget) -> void:
	if target in _owned_freezes:
		_owned_freezes.erase(target)
		target.unfreeze()


func cancel() -> void:
	if player.paste_aim == self:
		player.paste_aim = null
		_restore()
	queue_free()


func _restore() -> void:
	for key: Variant in _highlights:
		if is_instance_valid(key):
			var geometry := key as GeometryInstance3D
			geometry.set_instance_shader_parameter(&"highlight", _highlights[geometry])
			geometry.material_overlay = _overlays[geometry]
	for i in _targets.size():
		if is_instance_valid(_targets[i]):
			var target := _targets[i]
			_release_freeze(target)
			target.body.set_physics_process(_physics_enabled[target])
			# O overlay guardado no começo pode ser o papel de um cartaz que a colagem soltou
			# (ou a falta dele): o estado atual do inimigo decide.
			if target.body is EnemyGrunt:
				(target.body as EnemyGrunt).refresh_poster_paper()
	if is_instance_valid(_marker):
		_marker.hide()
	TimeControl.clear_slowmo()


func _exit_tree() -> void:
	if is_instance_valid(player) and player.paste_aim == self:
		player.paste_aim = null
		_restore()
