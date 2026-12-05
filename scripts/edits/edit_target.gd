class_name EditTarget
extends Node

# Componente de quem pode sofrer Edições de Realidade (GDD 4.2). O corpo dono
# consulta `frozen`/`gravity_scale` no próprio _physics_process e repassa os
# golpes recebidos durante a Pausa para `store_hit`, que acumula o knockback.

signal released(knockback: Vector3, hitstun: float)
## O corpo bateu no chão depois da queda do Estalo Apontado.
signal slam_landed

const CEILING_HEIGHT: float = 5.0
const CEILING_CLEARANCE: float = 0.3
const SLAM_HITSTUN: float = 0.5

var frozen: bool = false
## Parado no ar pelo Estalo Apontado (também `frozen`, mas não é o tempo parado da Pausa).
var suspended: bool = false
var gravity_scale: float = 1.0
var ceiling_y: float = INF
var pending_fall_damage: float = 0.0
@export var immune_to_invert: bool = false

var _stored_knockback: Vector3 = Vector3.ZERO
var _stored_hitstun: float = 0.0
var _freeze_serial: int = 0
var _invert_serial: int = 0
var _suspension_rise: Tween
var _slam_hitstun: float = 0.0

@onready var body := get_parent() as CharacterBody3D
@onready var plane: PlaneLock = body.get_node(^"PlaneLock")


func _ready() -> void:
	add_to_group(&"edit_targets")


func is_valid_target() -> bool:
	return plane.is_with_hero() and body.is_inside_tree() and body.visible


func freeze(duration: float) -> void:
	var serial := _start_freeze()
	await get_tree().create_timer(duration, false).timeout
	if serial == _freeze_serial and is_inside_tree():
		_release()


func _start_freeze() -> int:
	_freeze_serial += 1
	_cancel_suspension_rise()
	suspended = false
	if not frozen:
		frozen = true
		_stored_knockback = Vector3.ZERO
		_stored_hitstun = 0.0
	return _freeze_serial


## Descongela na hora (o herói soltou o tempo); os golpes guardados estouram como no fim normal.
func unfreeze() -> void:
	if frozen:
		_freeze_serial += 1
		_release()


func store_hit(hit: HitData) -> void:
	_stored_knockback += hit.knockback_world
	_stored_hitstun = maxf(_stored_hitstun, hit.hitstun)


## A subida é individual. O lançador conta o tempo de suspensão do grupo e chama a soltura.
func suspend(height: float, rise_time: float, _hold: float, slam_speed: float, slam_damage: float) -> Callable:
	if immune_to_invert:
		return Callable()
	var serial := _start_freeze()
	suspended = true
	# A suspensão substitui a Antigravidade e a cola na parede: o corpo fica parado no ar.
	_invert_serial += 1
	gravity_scale = 1.0
	ceiling_y = INF
	_slam_hitstun = 0.0
	if body is EnemyGrunt:
		(body as EnemyGrunt).wall_pin_left = 0.0
	height = _room_above(height)
	_suspension_rise = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	# Só a altura: Troca de Lugar e a projeção no plano 2D continuam valendo durante a subida.
	_suspension_rise.tween_property(body, ^"global_position:y", body.global_position.y + height, rise_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	return _slam.bind(serial, slam_speed, slam_damage)


# Quanto o corpo inteiro pode subir sem entrar no teto (varre a forma, não só o centro).
func _room_above(height: float) -> float:
	var collider := body.get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if not collider or not collider.shape:
		return height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = collider.shape
	query.transform = collider.global_transform
	query.motion = Vector3.UP * (height + CEILING_CLEARANCE)
	query.collision_mask = body.collision_mask
	query.exclude = [body.get_rid()]
	var fractions := body.get_world_3d().direct_space_state.cast_motion(query)
	if fractions.is_empty() or fractions[0] >= 1.0:
		return height
	return clampf(fractions[0] * (height + CEILING_CLEARANCE) - CEILING_CLEARANCE, 0.0, height)


func _slam(serial: int, speed: float, damage: float) -> bool:
	if serial != _freeze_serial or not is_inside_tree():
		return false
	pending_fall_damage = damage
	_slam_hitstun = maxf(_stored_hitstun, SLAM_HITSTUN)
	_stored_hitstun = _slam_hitstun
	# Todos caem juntos: um golpe guardado para cima (lançador) não segura ninguém no ar.
	_stored_knockback.y = minf(_stored_knockback.y, 0.0) - speed
	_release()
	return true


func _cancel_suspension_rise() -> void:
	if _suspension_rise:
		_suspension_rise.kill()
		_suspension_rise = null


## Antigravidade: sobe (gravidade invertida × `lift`) até `height` acima de onde estava e
## fica flutuando lá; ao fim de `duration`, despenca e toma `fall_damage` ao tocar o chão.
func invert(duration: float, fall_damage: float, height: float = CEILING_HEIGHT, lift: float = 1.0) -> void:
	if immune_to_invert:
		return
	_invert_serial += 1
	_slam_hitstun = 0.0
	var serial := _invert_serial
	ceiling_y = body.global_position.y + height
	gravity_scale = -lift
	await get_tree().create_timer(duration, false).timeout
	if serial == _invert_serial and is_inside_tree():
		gravity_scale = 1.0
		ceiling_y = INF
		pending_fall_damage = fall_damage


# Aplica a gravidade com escala e o teto invisível da Inversão.
func apply_gravity(velocity: Vector3, gravity: float, delta: float) -> Vector3:
	velocity.y -= gravity * gravity_scale * delta
	if gravity_scale < 0.0 and body.global_position.y >= ceiling_y:
		velocity.y = minf(velocity.y, 0.0)
	return velocity


# Devolve o dano de queda pendente ao tocar o chão (0 se não houver).
func consume_fall_damage() -> float:
	if pending_fall_damage <= 0.0 or not body.is_on_floor():
		return 0.0
	var amount := pending_fall_damage
	pending_fall_damage = 0.0
	if _slam_hitstun > 0.0:
		# O inimigo trata o dano de queda antes de aplicar o atordoamento do Estalo.
		_stun_after_slam.call_deferred(_freeze_serial, _slam_hitstun)
		_slam_hitstun = 0.0
		slam_landed.emit()
	return amount


func _stun_after_slam(serial: int, duration: float) -> void:
	# `stun` já recusa quem morreu com o dano da queda.
	if serial == _freeze_serial and is_inside_tree() and body is EnemyGrunt:
		(body as EnemyGrunt).stun(duration)


## Exílio: limpa as edições ativas para o corpo cair no chão.
func clear_effects() -> void:
	_freeze_serial += 1
	_invert_serial += 1
	_cancel_suspension_rise()
	frozen = false
	suspended = false
	_stored_knockback = Vector3.ZERO
	_stored_hitstun = 0.0
	gravity_scale = 1.0
	ceiling_y = INF
	pending_fall_damage = 0.0
	_slam_hitstun = 0.0


func _release() -> void:
	_cancel_suspension_rise()
	frozen = false
	suspended = false
	released.emit(_stored_knockback, _stored_hitstun)
	_stored_knockback = Vector3.ZERO
	_stored_hitstun = 0.0
