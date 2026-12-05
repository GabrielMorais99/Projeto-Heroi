class_name PointSnapEdit
extends RealityEdit

@export var reach: float = 22.0
@export var cone_degrees: float = 55.0
@export var height: float = 3.0
@export var rise_time: float = 0.25
@export var hold: float = 1.6
@export var slam_speed: float = 18.0
@export var slam_damage: float = 14.0


func can_execute(caster: PlayerController) -> bool:
	return not _aimed_targets(caster).is_empty()


func execute(caster: PlayerController) -> void:
	var releases: Array[Callable] = []
	var suspended_targets: Array[EditTarget] = []
	var landing := {"heard": false}
	var thud := func() -> void:
		# Um baque só para o bando inteiro, quando o primeiro bate no chão.
		if landing["heard"] or not is_instance_valid(caster):
			return
		landing["heard"] = true
		var sounds := caster.get_node_or_null(^"Sounds") as HeroSounds
		if sounds:
			sounds.play("hit_heavy")
	for target: EditTarget in _aimed_targets(caster):
		releases.append(target.suspend(height, rise_time, hold, slam_speed, slam_damage))
		suspended_targets.append(target)
		target.slam_landed.connect(thud, CONNECT_ONE_SHOT)
	# Tempo de jogo: a Pausa, a câmera lenta e o hitstop alongam a suspensão junto com o mundo.
	await caster.get_tree().create_timer(rise_time + hold, false).timeout
	for i in releases.size():
		var target := suspended_targets[i]
		var slammed: bool = releases[i].is_valid() and releases[i].call()
		# Quem saiu antes (Pausa, Exílio) não cai com este grupo: o baque não fica pendurado nele.
		if not slammed and is_instance_valid(target) and target.slam_landed.is_connected(thud):
			target.slam_landed.disconnect(thud)


func _aimed_targets(caster: PlayerController) -> Array[EditTarget]:
	var found: Array[EditTarget] = []
	var on_plane := Dimension.is_2d()
	var facing_side := caster.facing_direction.dot(Dimension.plane_axis)
	var rig := caster.get_node(^"CameraRig") as Node3D
	var forward := -rig.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var cone_dot := cos(deg_to_rad(cone_degrees * 0.5))
	for target: EditTarget in targets_in_radius(caster, reach):
		# Quem já está suspenso cai no prazo do próprio grupo; quem está morrendo não conta.
		if target.immune_to_invert or target.suspended or _is_dying(target):
			continue
		var offset := target.body.global_position - caster.global_position
		if on_plane:
			if offset.dot(Dimension.plane_axis) * facing_side > 0.0:
				found.append(target)
		else:
			offset.y = 0.0
			if not offset.is_zero_approx() and forward.dot(offset.normalized()) >= cone_dot:
				found.append(target)
	return found


func _is_dying(target: EditTarget) -> bool:
	var health := target.body.get_node_or_null(^"Health") as Health
	return health != null and health.is_dead()
