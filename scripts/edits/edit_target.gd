class_name EditTarget
extends Node

# Componente de quem pode sofrer Edições de Realidade (GDD 4.2). O corpo dono
# consulta `frozen`/`gravity_scale` no próprio _physics_process e repassa os
# golpes recebidos durante a Pausa para `store_hit`, que acumula o knockback.

signal released(knockback: Vector3, hitstun: float)

const CEILING_HEIGHT: float = 5.0

var frozen: bool = false
var gravity_scale: float = 1.0
var ceiling_y: float = INF
var pending_fall_damage: float = 0.0
@export var immune_to_invert: bool = false

var _stored_knockback: Vector3 = Vector3.ZERO
var _stored_hitstun: float = 0.0
var _freeze_serial: int = 0
var _invert_serial: int = 0

@onready var body := get_parent() as CharacterBody3D
@onready var plane: PlaneLock = body.get_node(^"PlaneLock")


func _ready() -> void:
	add_to_group(&"edit_targets")


func is_valid_target() -> bool:
	return plane.is_with_hero() and body.is_inside_tree() and body.visible


func freeze(duration: float) -> void:
	_freeze_serial += 1
	var serial := _freeze_serial
	if not frozen:
		frozen = true
		_stored_knockback = Vector3.ZERO
		_stored_hitstun = 0.0
	await get_tree().create_timer(duration, false).timeout
	if serial == _freeze_serial and is_inside_tree():
		_release()


## Descongela na hora (o herói soltou o tempo); os golpes guardados estouram como no fim normal.
func unfreeze() -> void:
	if frozen:
		_freeze_serial += 1
		_release()


func store_hit(hit: HitData) -> void:
	_stored_knockback += hit.knockback_world
	_stored_hitstun = maxf(_stored_hitstun, hit.hitstun)


## Antigravidade: sobe (gravidade invertida × `lift`) até `height` acima de onde estava e
## fica flutuando lá; ao fim de `duration`, despenca e toma `fall_damage` ao tocar o chão.
func invert(duration: float, fall_damage: float, height: float = CEILING_HEIGHT, lift: float = 1.0) -> void:
	if immune_to_invert:
		return
	_invert_serial += 1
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
	return amount


## Exílio: solta a Pausa e a Antigravidade para o corpo cair no chão.
func clear_effects() -> void:
	_freeze_serial += 1
	_invert_serial += 1
	frozen = false
	_stored_knockback = Vector3.ZERO
	_stored_hitstun = 0.0
	gravity_scale = 1.0
	ceiling_y = INF
	pending_fall_damage = 0.0


func _release() -> void:
	frozen = false
	released.emit(_stored_knockback, _stored_hitstun)
	_stored_knockback = Vector3.ZERO
	_stored_hitstun = 0.0
