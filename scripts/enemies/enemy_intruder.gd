class_name EnemyIntruder
extends EnemyGrunt

# O Intruso só atravessa o rasgo se o herói permanecer na camada-lar até o fim do aviso.
#
# Perseguidor (`pursuer`, o Paparazzo): vive no Real com os outros e, quando o herói
# estala para outra dimensão, vai atrás dele rasgando a tela — mas só alcança UMA
# (`reach_layer`). Se o herói for para outra, ele fica para trás no Real. Quando o herói
# sai da dimensão dele, fica preso lá por `return_delay` antes de voltar ao Real: é a
# janela para fugir de volta ao 3D.

## Perseguidor: começa no Real e segue o herói só até `reach_layer`.
@export var pursuer: bool = false
@export var reach_layer: int = 2
@export var return_delay: float = 2.0
@export var breach_delay: float = 1.0
@export var breach_label: String = "INTRUSO"
@export var breach_distance: float = 3.5
@export var tear_material: Material

var _breach_serial: int = 0
var _tear: MeshInstance3D


func _ready() -> void:
	super._ready()
	if pursuer:
		return
	_vanish()
	if _plane.is_home(Dimension.layer):
		_start_breach.call_deferred(_breach_serial)


func _on_hero_layer_changed(new_layer: int, previous_layer: int) -> void:
	if pursuer:
		_pursue(new_layer)
		return
	_breach_serial += 1
	if state == State.DEAD:
		return
	if visible and _plane.is_home(previous_layer) and _plane.is_home(new_layer):
		var spot := Dimension.project_to_plane(global_position)
		if spot.distance_to(_player.global_position) > 8.0:
			var along := (spot - _player.global_position).dot(Dimension.plane_axis)
			var direction := -Dimension.plane_axis if along < 0.0 else Dimension.plane_axis
			spot = _breach_spot(_player, direction * breach_distance)
		var facing := _visual.rotation
		_plane.move_to_layer(new_layer)
		global_position = spot
		_visual.rotation = facing
		reset_physics_interpolation()
		return
	_vanish()
	if _plane.is_home(new_layer):
		_start_breach(_breach_serial)


func _pursue(new_layer: int) -> void:
	_breach_serial += 1
	var serial := _breach_serial
	if state == State.DEAD:
		return
	_hide_tear()
	super._on_hero_layer_changed(new_layer, _plane.layer)
	if new_layer == _plane.layer:
		return
	if new_layer == reach_layer:
		if _is_hunting():
			get_tree().call_group(&"hud", &"show_alert", "%s VEM ATRÁS — %s" % [breach_label, Dimension.layer_name(new_layer)])
			_follow(serial, new_layer)
		return
	if _plane.layer == reach_layer:
		# O herói saiu da dimensão dele: fica preso lá um pouco, depois volta ao Real.
		_return_to_real(serial)
	elif new_layer != 0 and _is_hunting():
		get_tree().call_group(&"hud", &"show_alert", "%s NÃO ALCANÇA %s" % [breach_label, Dimension.layer_name(new_layer)])


# Está na caça: vivo, por perto e na mesma camada de onde o herói acabou de sair.
func _is_hunting() -> bool:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as PlayerController
	return _player != null and not _player.health.is_dead() \
			and global_position.distance_to(_player.global_position) <= stats.aggro_range


func _follow(serial: int, layer_to: int) -> void:
	var player := _player
	var axis := Dimension.plane_axis
	var side := -signf((global_position - player.global_position).dot(axis))
	if side == 0.0:
		side = 1.0
	# O rasgo abre do lado de onde ele vinha, a um passo do herói.
	var spot := _breach_spot(player, axis * -side * _breach_offset())
	_show_tear(spot)
	await get_tree().create_timer(breach_delay, false).timeout
	if serial != _breach_serial or state == State.DEAD or not is_inside_tree() or Dimension.layer != layer_to:
		return
	_hide_tear()
	_plane.move_to_layer(layer_to)
	global_position = spot
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_face(player.global_position - spot)
	if not is_stunned():
		_set_state(State.CHASE)
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig:
		rig.shake(0.18, 0.2)


func _return_to_real(serial: int) -> void:
	await get_tree().create_timer(return_delay, false).timeout
	if serial != _breach_serial or state == State.DEAD or not is_inside_tree():
		return
	if Dimension.layer == 0:
		get_tree().call_group(&"hud", &"show_alert", "%s VOLTOU" % breach_label)
	_plane.move_to_layer(0)
	reset_physics_interpolation()
	if Dimension.layer == 0 and not is_stunned():
		_set_state(State.CHASE)


func _start_breach(serial: int) -> void:
	if serial != _breach_serial or state == State.DEAD:
		return
	var player := get_tree().get_first_node_in_group(&"player") as PlayerController
	if not player:
		return
	var axis := Dimension.plane_axis
	var side := signf(player.facing_direction.dot(axis))
	if side == 0.0:
		side = 1.0
	_plane.move_to_layer(Dimension.layer)
	var spot := _breach_spot(player, axis * side * _breach_offset())
	_show_tear(spot)
	get_tree().call_group(&"hud", &"show_alert", "%s — %s" % [breach_label, Dimension.layer_name(_plane.layer)])
	await get_tree().create_timer(breach_delay, false).timeout
	if serial != _breach_serial or state == State.DEAD or not is_inside_tree():
		return
	_hide_tear()
	global_position = spot
	reset_physics_interpolation()
	velocity = Vector3.ZERO
	_player = player
	_face(player.global_position - spot)
	show()
	process_mode = Node.PROCESS_MODE_INHERIT
	_hurtbox.set_deferred(&"monitorable", true)
	if not is_stunned():
		_set_state(State.CHASE)
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig:
		rig.shake(0.18, 0.2)


func _breach_offset() -> float:
	return breach_distance


func _breach_spot(player: PlayerController, offset: Vector3) -> Vector3:
	var origin := Dimension.project_to_plane(player.global_position)
	var collider: CollisionShape3D = $CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collider.shape
	query.transform = Transform3D(Basis.IDENTITY, origin + collider.position + Vector3.UP * 0.05)
	query.collision_mask = collision_mask
	query.exclude = [player.get_rid(), get_rid()]
	query.motion = offset
	var space := get_world_3d().direct_space_state
	var fraction := space.cast_motion(query)[0]
	if offset.length() * fraction < PlaneLock.MIN_PLAYER_DISTANCE:
		query.motion = -offset
		var opposite := space.cast_motion(query)[0]
		if opposite > fraction:
			return origin - offset * opposite
	return origin + offset * fraction


func _vanish() -> void:
	_hide_tear()
	if state != State.DEAD:
		_attacks.cancel()
		_clear_windup()
		# Fora de cena a física para, mas o relógio do puxão da Montadora continua.
		_set_state(State.IDLE)
	hide()
	process_mode = Node.PROCESS_MODE_DISABLED
	_hurtbox.set_deferred(&"monitorable", false)


func _show_tear(spot: Vector3) -> void:
	_hide_tear()
	_tear = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.25, 2.6)
	_tear.mesh = quad
	_tear.material_override = tear_material
	get_parent().add_child(_tear)
	_tear.global_position = spot + Vector3.UP * 1.3
	var normal := Dimension.plane_axis.cross(Vector3.UP)
	_tear.look_at(_tear.global_position + normal, Vector3.UP)
	_tear.scale = Vector3(1.0, 0.05, 1.0)
	var grow := _tear.create_tween()
	grow.tween_property(_tear, "scale", Vector3.ONE, breach_delay * 0.6) \
			.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	grow.tween_property(_tear, "scale", Vector3(3.0, 1.1, 1.0), breach_delay * 0.4)


func _hide_tear() -> void:
	if is_instance_valid(_tear):
		_tear.queue_free()
	_tear = null
