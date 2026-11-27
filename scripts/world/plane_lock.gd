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
## Outra dimensão: o exilado voa até a parede alta mais perto (até esta distância) e vira
## pichação nela; sem parede por perto, fica deitado no chão.
const EXILE_WALL_REACH: float = 6.0
## Distância do corpo à parede enquanto pichado e inclinação máxima do grafite (graus).
const GRAFFITI_GAP: float = 0.45
const GRAFFITI_TILT: float = 12.0
## Mancha de spray atrás do pichado: tamanho (m) e cores sorteadas.
const SPLAT_SIZE: float = 2.6
const SPLAT_COLORS: Array[Color] = [Color(1.0, 0.25, 0.7), Color(1.0, 0.85, 0.15), Color(0.2, 0.95, 1.0),
		Color(0.55, 1.0, 0.3), Color(1.0, 0.5, 0.15)]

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
var _graffiti_overlays: Dictionary[GeometryInstance3D, Material] = {}
var _splat: MeshInstance3D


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


## Outra dimensão: vai para `new_layer` e fica lá congelado (sem prazo) até o herói
## trazê-lo de volta com `recall` ou entrar na mesma dimensão.
func exile(new_layer: int) -> void:
	if not draggable:
		return
	_away_left = INF
	move_to_layer(new_layer)


## Traz de volta à dimensão do herói (ou para casa, se o herói estiver nela).
func recall() -> void:
	if is_home(Dimension.layer):
		_away_left = 0.0
		move_to_layer(Dimension.layer)
	else:
		drag_to(Dimension.layer)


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
	var alpha := 0.0 if is_with_hero() or is_graffiti() else (EXILE_TRANSPARENCY if is_exiled() else GHOST_TRANSPARENCY)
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
		var wall := _nearby_wall()
		if wall.is_empty():
			# No chão: cabeça para onde ele olhava, rosto para cima.
			var lie := Basis((Vector3.UP + forward).normalized(), PI)
			model.global_basis = _flatten(Vector3.UP) * (lie * model.global_basis)
			model.global_position = _body.global_position - forward * EXILE_LIE_BACK + Vector3.UP * EXILE_LIFT
			# Pichado no chão: tinta opaca e a mancha de spray no piso.
			_apply_graffiti(model)
			_spray(_body.global_position + Vector3.UP * 0.015, Vector3.UP, false)
		else:
			# Pichado: o corpo vai para o pé da parede e o desenho fica em pé nela, virado
			# para fora, meio torto como grafite e com o traço chapado do modo Desenho.
			var normal: Vector3 = wall.normal
			var foot := Vector3(wall.position.x, _body.global_position.y, wall.position.z) + normal * GRAFFITI_GAP
			_body.global_position = foot
			_body.velocity = Vector3.ZERO
			_body.reset_physics_interpolation()
			var turn := Basis(Vector3.UP, forward.signed_angle_to(normal, Vector3.UP))
			var tilt := Basis(normal, deg_to_rad(randf_range(-GRAFFITI_TILT, GRAFFITI_TILT)))
			model.global_basis = _flatten(normal) * (tilt * (turn * model.global_basis))
			var spot: Vector3 = wall.position + normal * EXILE_LIFT
			model.global_position = Vector3(spot.x, foot.y + 0.1, spot.z)
			_apply_graffiti(model)
			_spray(Vector3(wall.position.x, foot.y + 1.0, wall.position.z) + normal * 0.015, normal, true)
		model.reset_physics_interpolation()
	elif _exile_model:
		_clear_graffiti()
		_exile_model.transform = _exile_rest
		_exile_model.process_mode = Node.PROCESS_MODE_INHERIT
		_exile_model.reset_physics_interpolation()
		_exile_model = null


func is_graffiti() -> bool:
	return not _graffiti_overlays.is_empty()


func _apply_graffiti(model: Node3D) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/paper_hero.gdshader")
	for node: Node in model.find_children("*", "GeometryInstance3D", true, false):
		var mesh := node as GeometryInstance3D
		_graffiti_overlays[mesh] = mesh.material_overlay
		mesh.material_overlay = paint
		mesh.transparency = 0.0


func _clear_graffiti() -> void:
	for mesh: GeometryInstance3D in _graffiti_overlays:
		if is_instance_valid(mesh):
			mesh.material_overlay = _graffiti_overlays[mesh]
	_graffiti_overlays.clear()
	if is_instance_valid(_splat):
		_splat.queue_free()
	_splat = null


# Mancha de spray colada na superfície (parede ou chão), que se abre em 0,25 s.
func _spray(where: Vector3, normal: Vector3, drips: bool) -> void:
	if is_instance_valid(_splat):
		_splat.queue_free()
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/graffiti_splat.gdshader")
	material.set_shader_parameter(&"paint", SPLAT_COLORS.pick_random())
	material.set_shader_parameter(&"seed", randf() * 100.0)
	material.set_shader_parameter(&"drips", drips)
	material.set_shader_parameter(&"reveal", 0.0)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * SPLAT_SIZE
	_splat = MeshInstance3D.new()
	_splat.mesh = quad
	_splat.material_override = material
	_splat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_splat.top_level = true
	_body.add_child(_splat)
	# O quad olha para +Z: alinhar +Z com a normal da superfície.
	var up := Vector3.UP if absf(normal.y) < 0.9 else Vector3.FORWARD
	_splat.global_transform = Transform3D(Basis.looking_at(-normal, up), where)
	var grow := _splat.create_tween()
	grow.tween_method(func(value: float) -> void: material.set_shader_parameter(&"reveal", value), 0.0, 1.0, 0.25) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _apply_transparency(node: Node, alpha: float) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			(child as GeometryInstance3D).transparency = alpha
		_apply_transparency(child, alpha)


## Achata ao longo de `normal`, mantendo `EXILE_THICKNESS` da espessura.
func _flatten(normal: Vector3) -> Basis:
	var keep := 1.0 - EXILE_THICKNESS
	return Basis(
			Vector3.RIGHT - normal * (keep * normal.x),
			Vector3.UP - normal * (keep * normal.y),
			Vector3.BACK - normal * (keep * normal.z))


# Parede vertical a até EXILE_WALL_REACH do corpo (o ponto mais perto), ou vazio.
func _nearby_wall() -> Dictionary:
	var space := _body.get_world_3d().direct_space_state
	var origin := _body.global_position + Vector3.UP * 0.9
	var best: Dictionary = {}
	var best_distance := INF
	for i in 8:
		var direction := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * EXILE_WALL_REACH, 1)
		query.exclude = [_body.get_rid()]
		var hit := space.intersect_ray(query)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.3:
			continue
		# Só parede de verdade: tem que cobrir o corpo inteiro (um raio na altura da cabeça
		# também bate), não a lateral baixa de uma rampa ou caixa.
		var high := origin + Vector3.UP * 1.2
		var high_query := PhysicsRayQueryParameters3D.create(high, high + direction * (EXILE_WALL_REACH + 0.3), 1)
		high_query.exclude = [_body.get_rid()]
		if space.intersect_ray(high_query).is_empty():
			continue
		var distance := origin.distance_to(hit.position)
		if distance < best_distance:
			best_distance = distance
			var flat_normal: Vector3 = hit.normal
			flat_normal.y = 0.0
			best = {"position": hit.position, "normal": flat_normal.normalized()}
	return best
