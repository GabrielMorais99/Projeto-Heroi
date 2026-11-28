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
## Exílio: o exilado cai, e vira desenho achatado na superfície mais perto, ali mesmo:
## na parede se houver uma até `GAP_WALL_REACH`, senão deitado no chão.
const GAP_WALL_REACH: float = 1.6
const GAP_THICKNESS: float = 0.06
const GAP_FLOOR_BACK: float = 0.9
const GAP_FLOOR_LIFT: float = 0.03
const GAP_WALL_INSET: float = 0.04

@export var home_layer: int = 0
@export var extra_home_layers: Array[int] = []
@export var drag_timeout: float = 3.0
@export var draggable: bool = true
## Pode ir para o Exílio (vale até para quem não é arrastável, como a chefe).
@export var exilable: bool = true

var layer: int = 0
var on_plane: bool:
	get:
		return layer != 0 and not is_drawn()
## Exilado que o herói acordou com um golpe em Modo Desenho: luta, mas continua desenho.
var awake: bool = false

@onready var _body := get_parent() as CharacterBody3D
@onready var _hurtbox: Hurtbox = _body.get_node("Hurtbox")

var _away_left: float = 0.0
var _exile_model: Node3D
var _exile_rest: Transform3D
var _exile_laid: bool = false
var _paper_material: ShaderMaterial
var _paper_watch: bool = false


func _ready() -> void:
	layer = home_layer
	_hurtbox.layer = layer
	_hurtbox.hit_received.connect(_on_hit_received)
	Dimension.layer_changed.connect(_on_hero_layer_changed)
	_refresh_ghost()


func _physics_process(delta: float) -> void:
	if is_home(layer) or delta <= 0.0:
		return
	if _exile_model and not _exile_laid and _body.is_on_floor():
		_lay_on_surface()
	_away_left = maxf(0.0, _away_left - delta)
	if _away_left == 0.0:
		move_to_layer(home_layer)


func is_home(candidate: int) -> bool:
	return candidate == home_layer or candidate in extra_home_layers


func is_with_hero() -> bool:
	return layer == Dimension.layer or (awake and is_drawn())


## No Exílio: fora de casa e numa camada onde o herói não está. É desenho no chão ou na parede.
func is_drawn() -> bool:
	return not is_home(layer) and layer != Dimension.layer


## Golpe do herói em Modo Desenho: o exilado acorda e luta, ainda como desenho no chão.
func wake() -> void:
	if not is_exiled():
		return
	awake = true
	if not _paper_watch:
		var player := get_tree().get_first_node_in_group(&"player") as PlayerController
		if player:
			player.paper_changed.connect(_on_hero_paper_changed)
			_paper_watch = true
	_refresh_ghost()


## O herói saiu do Modo Desenho: quem estava acordado no Exílio congela de novo onde estiver.
func sleep() -> void:
	if not awake:
		return
	awake = false
	_exile_laid = false
	_refresh_ghost()
	layer_changed.emit(layer)


func _on_hero_paper_changed(active: bool) -> void:
	if not active:
		sleep()


## Fora de casa e longe do herói: foi jogado em outra dimensão. Fica congelado como um
## desenho no chão até o herói entrar nela ou o tempo acabar.
func is_exiled() -> bool:
	return is_drawn() and not awake


func constrain_velocity(v: Vector3) -> Vector3:
	if on_plane:
		return Dimension.plane_axis * v.dot(Dimension.plane_axis) + Vector3.UP * v.y
	return v


func correct_drift() -> void:
	if on_plane:
		_body.global_position = Dimension.project_to_plane(_body.global_position)


## Exílio: vai para `new_layer` sem sair do lugar e fica lá congelado (sem prazo) até o herói
## trazê-lo de volta com `recall` ou entrar na mesma dimensão.
func exile(new_layer: int) -> void:
	if not exilable:
		return
	_away_left = INF
	var edit := _body.get_node_or_null(^"EditTarget") as EditTarget
	if edit:
		edit.clear_effects()
	move_to_layer(new_layer, false)


## Traz de volta à dimensão do herói (ou para casa, se o herói estiver nela).
func recall() -> void:
	if is_home(Dimension.layer):
		_away_left = 0.0
		move_to_layer(Dimension.layer)
	else:
		# Vem mesmo sem ser arrastável (a chefe): fica um tempo com o herói e depois volta para casa.
		_away_left = drag_timeout
		move_to_layer(Dimension.layer)


func drag_to(new_layer: int) -> void:
	if not draggable:
		return
	_away_left = drag_timeout
	move_to_layer(new_layer)


func move_to_layer(new_layer: int, snap: bool = true) -> void:
	if new_layer == layer:
		return
	awake = false
	layer = new_layer
	_hurtbox.layer = layer
	if on_plane and snap:
		_snap_to_plane()
	_refresh_ghost()
	layer_changed.emit(layer)


func _on_hit_received(_hit: HitData) -> void:
	if not is_home(layer) and not is_drawn():
		_away_left = drag_timeout


func _on_hero_layer_changed(_new_layer: int, previous_layer: int) -> void:
	awake = false
	if not is_home(layer) and layer == previous_layer:
		move_to_layer(home_layer)
	# O herói entrou na dimensão onde este exilado estava: agora a luta é no plano dele.
	elif on_plane and is_with_hero():
		_snap_to_plane()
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
	# Exilado vira desenho opaco, como o herói no modo Desenho; o resto que está
	# noutra camada fica fantasma.
	var alpha := 0.0 if is_with_hero() or is_drawn() else GHOST_TRANSPARENCY
	_apply_transparency(_body, alpha)
	_refresh_exile_pose()


# Exilado: congela o modelo na pose do momento (sem animar). Desfaz ao voltar.
func _refresh_exile_pose() -> void:
	var model := _body.get_node_or_null(^"Visual/Model") as Node3D
	if not model:
		return
	if is_drawn():
		if not _exile_model:
			_exile_model = model
			_exile_rest = model.transform
			_exile_laid = false
			_set_paper(model, true)
		# Dormindo: pose congelada. Acordado: anima, e o _process o mantém deitado no chão.
		model.process_mode = Node.PROCESS_MODE_INHERIT if awake else Node.PROCESS_MODE_DISABLED
	elif _exile_model:
		_exile_model.process_mode = Node.PROCESS_MODE_INHERIT
		_exile_model.transform = _exile_rest
		_set_paper(_exile_model, false)
		_exile_model = null
		_exile_laid = false


# Acordado no Exílio: o modelo anima e anda deitado no chão, com a cabeça para onde ele olha,
# igual ao herói no Modo Desenho.
func _process(_delta: float) -> void:
	if not _exile_model or not awake:
		return
	var visual := _exile_model.get_parent_node_3d()
	var base := visual.global_basis * _exile_rest.basis
	var front := -visual.global_basis.z
	front.y = 0.0
	if front.is_zero_approx():
		return
	front = front.normalized()
	# De perfil no papel, nos mesmos eixos do herói: cabeça para o "cima" do desenho e frente
	# para um dos lados, para os golpes saírem dentro do plano.
	var player := get_tree().get_first_node_in_group(&"player") as PlayerController
	var paper_up := player.paper_up if player else Vector3.FORWARD
	var paper_side := player.paper_side if player else Vector3.RIGHT
	var facing := front.dot(paper_side)
	if absf(facing) < 0.2 and player:
		facing = (player.global_position - _body.global_position).dot(paper_side)
	var side := paper_side * (1.0 if facing >= 0.0 else -1.0)
	var upright := Basis(front, Vector3.UP, front.cross(Vector3.UP))
	var drawn := Basis(side, paper_up, side.cross(paper_up))
	_exile_model.global_basis = _flatten(Vector3.UP) * (drawn * upright.inverse() * base)
	_exile_model.global_position = _body.get_global_transform_interpolated().origin + Vector3.UP * GAP_FLOOR_LIFT


# Já no chão: achata o modelo na parede mais perto (de frente para fora) ou deitado no piso.
func _lay_on_surface() -> void:
	_exile_laid = true
	var model := _exile_model
	var base := model.global_basis.orthonormalized()
	var front := base.z
	front.y = 0.0
	front = Vector3.FORWARD if front.is_zero_approx() else front.normalized()
	var foot := _body.global_position
	var wall := _nearest_wall(foot + Vector3.UP * 1.0)
	if not wall.is_empty():
		var normal: Vector3 = wall.normal
		normal.y = 0.0
		normal = normal.normalized()
		# Gira em Y para o rosto olhar para fora da parede, depois achata contra ela.
		var turn := Basis(Vector3.UP, front.signed_angle_to(normal, Vector3.UP))
		model.global_basis = _flatten(normal) * (turn * base)
		var at: Vector3 = wall.position
		model.global_position = Vector3(at.x, foot.y, at.z) + normal * GAP_WALL_INSET
	else:
		# Meia-volta na bissetriz de cima e frente: a cabeça vai para a frente, o rosto para cima.
		var lie := Basis((Vector3.UP + front).normalized(), PI)
		model.global_basis = _flatten(Vector3.UP) * (lie * base)
		model.global_position = foot - front * GAP_FLOOR_BACK + Vector3.UP * GAP_FLOOR_LIFT
	model.reset_physics_interpolation()


# Mesmo traço do herói no modo Desenho: cores chapadas e contorno de tinta.
func _set_paper(model: Node3D, active: bool) -> void:
	if active and not _paper_material:
		_paper_material = ShaderMaterial.new()
		_paper_material.shader = preload("res://shaders/paper_hero.gdshader")
	for mesh: Node in model.find_children("*", "GeometryInstance3D", true, false):
		(mesh as GeometryInstance3D).material_overlay = _paper_material if active else null


func _nearest_wall(origin: Vector3) -> Dictionary:
	var space := _body.get_world_3d().direct_space_state
	var best: Dictionary = {}
	var best_distance := INF
	for i in 12:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * GAP_WALL_REACH, 1)
		query.exclude = [_body.get_rid()]
		var hit := space.intersect_ray(query)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.3:
			continue
		var distance := origin.distance_to(hit.position)
		if distance < best_distance:
			best_distance = distance
			best = hit
	return best


func _flatten(normal: Vector3) -> Basis:
	var keep := 1.0 - GAP_THICKNESS
	return Basis(
			Vector3.RIGHT - normal * (keep * normal.x),
			Vector3.UP - normal * (keep * normal.y),
			Vector3.BACK - normal * (keep * normal.z))


func _apply_transparency(node: Node, alpha: float) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			(child as GeometryInstance3D).transparency = alpha
		_apply_transparency(child, alpha)
