class_name EnemyIntruder
extends EnemyGrunt

# Intruso (GDD 4.1, ADR-004): vive numa única dimensão 2D (PlaneLock.home_layer)
# e só existe para o herói quando ele está nela. Ao entrar nessa camada, um rasgo
# aparece perto do herói e, depois de `breach_delay`, o Intruso atravessa por ele.
# Quando o herói sai da camada, o Intruso some (fica preso na dimensão dele).

@export var breach_delay: float = 1.0
@export var breach_distance: float = 3.5
@export var tear_material: Material

var _breach_serial: int = 0
var _tear: MeshInstance3D


func _ready() -> void:
	super._ready()
	_vanish()


func _on_hero_layer_changed(new_layer: int, _previous_layer: int) -> void:
	_breach_serial += 1
	if new_layer == _plane.home_layer and state != State.DEAD:
		_start_breach(_breach_serial)
	else:
		_vanish()


func _start_breach(serial: int) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as PlayerController
	if not player:
		return
	var axis := Dimension.plane_axis
	var side := signf(player.facing_direction.dot(axis))
	if side == 0.0:
		side = 1.0
	var spot := Dimension.project_to_plane(player.global_position + axis * side * breach_distance)
	_show_tear(spot)
	get_tree().call_group(&"hud", &"show_alert", "INTRUSO — %s" % Dimension.layer_name(_plane.home_layer))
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
	_set_state(State.CHASE)
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig:
		rig.shake(0.18, 0.2)


func _vanish() -> void:
	_hide_tear()
	if state != State.DEAD:
		_attacks.cancel()
		_clear_windup()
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
