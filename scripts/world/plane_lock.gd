class_name PlaneLock
extends Node

# Pertencimento a uma camada de dimensão (ADR-004).
# A entidade vive em `home_layer` (capangas e bonecos: 0 = Real). Ela só sai de
# casa arrastada pelo herói (Dimension Cancel) e volta quando o herói deixa a
# camada ou quando passa `drag_timeout` sem ser atingida. Fora de uma camada 2D
# a entidade anda livre; numa camada 2D fica presa ao plano. Quem não está na
# camada do herói vira "fantasma" e não toca nem é tocado.

signal layer_changed(new_layer: int)

const MIN_PLAYER_DISTANCE: float = 1.2
const GHOST_TRANSPARENCY: float = 0.55
## Exilado (jogado em outra dimensão): vira um desenho deitado no chão, quase sem espessura.
const EXILE_THICKNESS: float = 0.06
const EXILE_LIE_BACK: float = 0.9
const EXILE_LIFT: float = 0.03
const EXILE_TRANSPARENCY: float = 0.25

@export var home_layer: int = 0
@export var extra_home_layers: Array[int] = []
@export var drag_timeout: float = 3.0
@export var draggable: bool = true

var layer: int = 0
var on_plane: bool:
	get:
		return layer != 0

@onready var _body := get_parent() as CharacterBody3D
@onready var _hurtbox: Hurtbox = _body.get_node("Hurtbox")

var _away_left: float = 0.0
var _exile_model: Node3D
var _exile_rest: Transform3D


func _ready() -> void:
	layer = home_layer
	_hurtbox.layer = layer
	_hurtbox.hit_received.connect(_on_hit_received)
	Dimension.layer_changed.connect(_on_hero_layer_changed)
	_refresh_ghost()


func _physics_process(delta: float) -> void:
	if is_home(layer) or delta <= 0.0:
		return
	_away_left = maxf(0.0, _away_left - delta)
	if _away_left == 0.0:
		move_to_layer(home_layer)


func is_home(candidate: int) -> bool:
	return candidate == home_layer or candidate in extra_home_layers


func is_with_hero() -> bool:
	return layer == Dimension.layer


## Fora de casa e longe do herói: foi jogado em outra dimensão. Fica congelado como um
## desenho no chão até o herói entrar nela ou o tempo acabar.
func is_exiled() -> bool:
	return not is_home(layer) and not is_with_hero()


func constrain_velocity(v: Vector3) -> Vector3:
	if on_plane:
		return Dimension.plane_axis * v.dot(Dimension.plane_axis) + Vector3.UP * v.y
	return v


func correct_drift() -> void:
	if on_plane:
		_body.global_position = Dimension.project_to_plane(_body.global_position)


func drag_to(new_layer: int) -> void:
	if not draggable:
		return
	_away_left = drag_timeout
	move_to_layer(new_layer)


func move_to_layer(new_layer: int) -> void:
	if new_layer == layer:
		return
	layer = new_layer
	_hurtbox.layer = layer
	if on_plane:
		_snap_to_plane()
	_refresh_ghost()
	layer_changed.emit(layer)


func _on_hit_received(_hit: HitData) -> void:
	if not is_home(layer):
		_away_left = drag_timeout


func _on_hero_layer_changed(_new_layer: int, previous_layer: int) -> void:
	if not is_home(layer) and layer == previous_layer:
		move_to_layer(home_layer)
	_refresh_ghost()


func _snap_to_plane() -> void:
	var projected := Dimension.project_to_plane(_body.global_position)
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


func _refresh_ghost() -> void:
	var alpha := 0.0 if is_with_hero() else (EXILE_TRANSPARENCY if is_exiled() else GHOST_TRANSPARENCY)
	_apply_transparency(_body, alpha)
	_refresh_exile_pose()


# Deita o modelo no chão (cabeça para onde ele olhava, rosto para cima), achatado como
# uma pintura no piso, e para as animações. Desfaz ao voltar.
func _refresh_exile_pose() -> void:
	var model := _body.get_node_or_null(^"Visual/Model") as Node3D
	if not model:
		return
	if is_exiled():
		if _exile_model:
			return
		if model.top_level:
			model.top_level = false
		_exile_model = model
		_exile_rest = model.transform
		model.process_mode = Node.PROCESS_MODE_DISABLED
		var forward := -(model.get_parent_node_3d().global_basis.z)
		forward.y = 0.0
		forward = forward.normalized() if not forward.is_zero_approx() else Vector3.FORWARD
		var lie := Basis((Vector3.UP + forward).normalized(), PI)
		var keep := 1.0 - EXILE_THICKNESS
		var flat := Basis(Vector3.RIGHT, Vector3.UP * (1.0 - keep), Vector3.BACK)
		model.global_basis = flat * (lie * model.global_basis)
		model.global_position = _body.global_position - forward * EXILE_LIE_BACK + Vector3.UP * EXILE_LIFT
		model.reset_physics_interpolation()
	elif _exile_model:
		_exile_model.transform = _exile_rest
		_exile_model.process_mode = Node.PROCESS_MODE_INHERIT
		_exile_model.reset_physics_interpolation()
		_exile_model = null


func _apply_transparency(node: Node, alpha: float) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			(child as GeometryInstance3D).transparency = alpha
		_apply_transparency(child, alpha)
