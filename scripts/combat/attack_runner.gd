class_name AttackRunner
extends Node

signal attack_started(attack: AttackData)
signal attack_hit(attack: AttackData, target: Hurtbox)
signal attack_ended

const FRAMES_PER_SECOND: float = 60.0

## Pivô que acompanha a física do ator, inclusive entre as poses desenhadas no 2D.
@export var facing_node: Node3D
@export_flags_3d_physics var target_mask: int = 2
@export var show_hitboxes: bool = true

@onready var _actor := get_parent() as Node3D
@onready var _enemy := get_parent() as EnemyGrunt

var move_set: MoveSet
var damage_multiplier: float = 1.0
var current_attack: AttackData
var just_activated: bool = false
var cancel_action: StringName
var _elapsed: float = 0.0
var _buffered_action: StringName
var _buffer_left: float = 0.0
var _air_route_used: bool = false
var _hitbox: Area3D
var _hit_targets: Dictionary[Hurtbox, bool] = {}


func _ready() -> void:
	attack_hit.connect(_on_attack_hit)
	set_physics_process(_enemy != null)


func _physics_process(_delta: float) -> void:
	# A IA congela seus próprios ticks, mas a área do ataque continua na física.
	if _enemy._edit.frozen and _enemy.state in [EnemyGrunt.State.WINDUP, EnemyGrunt.State.ATTACK]:
		_enemy.velocity.x = 0.0
		_enemy.velocity.z = 0.0
		_enemy._set_state(EnemyGrunt.State.RECOVER, minf(0.25, _enemy.stats.attack_cooldown))


func _on_attack_hit(attack: AttackData, target: Hurtbox) -> void:
	TimeControl.hitstop(attack.hitstop_frames / FRAMES_PER_SECOND)
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig:
		var direction := (target.global_position - _actor.global_position).slide(Vector3.UP)
		if direction.is_zero_approx():
			direction = (facing_node.global_basis * _visual_vector(attack.knockback)).slide(Vector3.UP)
		if direction.is_zero_approx():
			direction = -facing_node.global_basis.z
		rig.shake(attack.screen_shake, 0.15, direction)


func is_attacking() -> bool:
	return current_attack != null


func can_cancel() -> bool:
	return current_attack != null and _reached_frame(current_attack.cancel_frame)


func get_move_multiplier() -> float:
	return current_attack.move_multiplier if current_attack else 1.0


func get_lunge_speed() -> float:
	if is_in_startup():
		return current_attack.lunge_speed
	return 0.0


func is_in_startup() -> bool:
	return current_attack != null and not _reached_frame(current_attack.startup_frames)


func reset_air_route() -> void:
	_air_route_used = false


func buffer_input(action: StringName) -> void:
	if move_set:
		_buffered_action = action
		_buffer_left = move_set.input_buffer_time


func cancel() -> void:
	_buffered_action = &""
	if current_attack:
		_finish_attack()


func consume_cancel(action: StringName) -> void:
	if _buffered_action == action:
		_buffered_action = &""
	cancel_action = &""
	if current_attack:
		_finish_attack()


func preserve_attack_for_dash(duration: float) -> void:
	if _buffered_action == &"attack_light" or _buffered_action == &"attack_heavy":
		_buffer_left = maxf(_buffer_left, duration)


func process_attack(delta: float, grounded: bool, defer_start: bool = false,
		block_attacks: bool = false) -> void:
	just_activated = false
	cancel_action = &""
	if current_attack:
		_elapsed += delta
		var end_frame := current_attack.startup_frames + current_attack.active_frames
		if _reached_frame(end_frame + current_attack.recovery_frames):
			_finish_attack()

	if _buffered_action != &"":
		if not current_attack or can_cancel():
			match _buffered_action:
				&"attack_light", &"attack_heavy":
					if not current_attack and defer_start and not block_attacks:
						return
					if not block_attacks:
						_try_buffered_attack(grounded)
				_:
					cancel_action = _buffered_action
		_buffer_left -= delta
		if _buffer_left < 0.0 and not is_zero_approx(_buffer_left):
			_buffered_action = &""

	if current_attack:
		var active_end := current_attack.startup_frames + current_attack.active_frames
		if _reached_frame(active_end):
			_remove_hitbox()
		elif _reached_frame(current_attack.startup_frames) and not _hitbox:
			_create_hitbox()
			just_activated = true


func _try_buffered_attack(grounded: bool) -> void:
	var light := _buffered_action == &"attack_light"
	var next: AttackData
	if grounded and not light and move_set.heavy_override and current_attack != move_set.heavy_override:
		next = move_set.heavy_override
	elif current_attack:
		next = current_attack.next_light if light else current_attack.next_heavy
	elif grounded:
		next = move_set.ground_light if light else move_set.ground_heavy
	else:
		if _air_route_used:
			_buffered_action = &""
			return
		next = move_set.air_light if light else move_set.air_heavy
		_air_route_used = next != null
	if next:
		start_attack(next)


func start_attack(attack: AttackData) -> void:
	cancel()
	current_attack = attack
	_elapsed = 0.0
	attack_started.emit(attack)


func _reached_frame(frame: int) -> bool:
	var seconds := frame / FRAMES_PER_SECOND
	return _elapsed >= seconds or is_equal_approx(_elapsed, seconds)


func _finish_attack() -> void:
	_remove_hitbox()
	_hit_targets.clear()
	current_attack = null
	just_activated = false
	attack_ended.emit()


func _remove_hitbox() -> void:
	if _hitbox:
		_hitbox.queue_free()
		_hitbox = null


func _create_hitbox() -> void:
	var box := BoxShape3D.new()
	box.size = current_attack.hitbox_size
	var collision := CollisionShape3D.new()
	collision.shape = box
	_hitbox = Area3D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = target_mask
	_hitbox.monitorable = false
	_hitbox.position = _visual_vector(current_attack.hitbox_offset)
	_hitbox.add_child(collision)
	if show_hitboxes:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(1.0, 0.45, 0.0, 0.35)
		var mesh := BoxMesh.new()
		mesh.size = box.size
		mesh.material = material
		var preview := MeshInstance3D.new()
		preview.mesh = mesh
		preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hitbox.add_child(preview)
	_hitbox.area_entered.connect(_on_hitbox_entered.bind(_hitbox))
	facing_node.add_child(_hitbox)


func _on_hitbox_entered(area: Area3D, source: Area3D) -> void:
	if _enemy and _enemy._edit.frozen:
		return
	var target := area as Hurtbox
	if source != _hitbox or not target or _hit_targets.has(target) or _actor.is_ancestor_of(target):
		return
	var own_layer := get_layer()
	var hit_layer := own_layer
	var hero := _actor as PlayerController
	var target_hero := target.get_parent() as PlayerController
	var attacker_lock := _actor.get_node_or_null(^"PlaneLock") as PlaneLock
	if hero and hero.paper_mode and not Dimension.is_2d():
		# Herói em Modo Desenho: ele é desenho, então só luta com quem também é (os exilados).
		# O golpe acorda o exilado, que continua desenho no chão. Quem está em 3D não interage.
		var lock := target.get_parent().get_node_or_null(^"PlaneLock") as PlaneLock
		if not lock or not lock.is_drawn():
			return
		lock.wake()
		hit_layer = target.layer
	elif target_hero and target_hero.paper_mode and not target_hero.wall_mode \
			and not Dimension.is_2d() and attacker_lock and attacker_lock.awake and attacker_lock.is_drawn():
		# Exilado acordado no Modo Desenho: seus golpes alcançam o herói desenhado no papel.
		hit_layer = target.layer
	elif current_attack.cuts_dimensions:
		var lock := target.get_parent().get_node_or_null(^"PlaneLock") as PlaneLock
		if lock and lock.is_drawn():
			lock.wake()
		hit_layer = target.layer
	elif target.layer != own_layer:
		return
	_hit_targets[target] = true
	var hit := HitData.new()
	hit.attack = current_attack
	hit.attacker = _actor
	hit.damage = current_attack.damage * damage_multiplier
	hit.hitstun = current_attack.hitstun_frames / FRAMES_PER_SECOND
	hit.layer = hit_layer
	hit.knockback_world = facing_node.global_basis * _visual_vector(current_attack.knockback)
	if target.receive_hit(hit):
		attack_hit.emit(hit.attack, target)


func get_layer() -> int:
	var own := _actor.get_node_or_null(^"Hurtbox") as Hurtbox
	return own.layer if own else Dimension.layer


func _visual_vector(value: Vector3) -> Vector3:
	return Vector3(value.x, value.y, -value.z)
