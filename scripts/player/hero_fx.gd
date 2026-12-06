class_name HeroFx
extends Node
## Efeitos de "realidade corrompida" em volta do herói. Por enquanto: inimigo derrotado se
## desfaz em blocos de pixel, como arquivo apagado, em vez de só sumir.

## Um inimigo acabou de se desfazer.
signal dissolved

@export var block_count: int = 30
@export var block_size: float = 0.13
@export var palette: Array[Color] = [
	Color(0.95, 0.2, 0.85), Color(0.35, 0.92, 1.0), Color(1.0, 1.0, 1.0), Color(0.1, 0.08, 0.2),
]

var _mesh: BoxMesh
var _materials: Array[StandardMaterial3D] = []


func _ready() -> void:
	_mesh = BoxMesh.new()
	_mesh.size = Vector3.ONE * block_size
	for color: Color in palette:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color
		_materials.append(material)
	var player := get_parent() as PlayerController
	if player:
		player.dimension_cut.connect(_on_dimension_cut.bind(player))
	get_tree().node_added.connect(_watch)
	for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
		_watch(enemy)


func _fx_host(fallback: Node) -> Node:
	return get_tree().current_scene if get_tree().current_scene else fallback.get_parent()


func _watch(node: Node) -> void:
	if not node.is_in_group(&"enemies"):
		return
	# O nó entra na árvore antes dos filhos ficarem prontos.
	await get_tree().process_frame
	if not is_instance_valid(node):
		return
	var health := node.get_node_or_null(^"Health") as Health
	if health and not health.died.is_connected(_dissolve):
		health.died.connect(_dissolve.bind(node))


func _dissolve(enemy: Node) -> void:
	var body := enemy as Node3D
	if not body or not is_inside_tree():
		return
	var host := _fx_host(body)
	if not host:
		return
	var origin := body.global_position
	dissolved.emit()
	_spawn_pixels(host, origin, block_count, 13)


func sword_pixels(origin: Vector3) -> void:
	_spawn_pixels(_fx_host(self), origin, 8, 2)


func _spawn_pixels(host: Node, origin: Vector3, count: int, height: int) -> void:
	for i in count:
		var block := MeshInstance3D.new()
		block.mesh = _mesh
		block.material_override = _materials[i % _materials.size()]
		block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_tree().current_scene.add_child(block)
		# Blocos alinhados numa grade, como pixels do corpo.
		var cell := Vector3(randi_range(-2, 2), randi_range(0, height), randi_range(-1, 1)) * block_size
		block.global_position = origin + cell
		var drift := Vector3(randf_range(-1.0, 1.0), randf_range(0.4, 1.6), randf_range(-1.0, 1.0))
		var life := randf_range(0.45, 0.95)
		var tween := block.create_tween().set_parallel()
		tween.tween_property(block, ^"global_position", block.global_position + drift, life).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(block, ^"scale", Vector3.ZERO, life).set_delay(life * 0.35)
		tween.chain().tween_callback(block.queue_free)


func _on_dimension_cut(attack: AttackData, player: PlayerController) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(0.8, 0.98, 1.0, 0.95)
	var quad := QuadMesh.new()
	quad.size = Vector2(attack.hitbox_size.z, 0.28)
	quad.material = material
	var blade := MeshInstance3D.new()
	blade.mesh = quad
	blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_host(player).add_child(blade)
	var forward := player.facing_direction
	blade.global_basis = Basis(forward, Vector3.UP.cross(forward), Vector3.UP)
	blade.global_position = player.global_position + forward * attack.hitbox_offset.z + Vector3.UP * 0.1
	var tween := blade.create_tween().set_ignore_time_scale(true)
	tween.tween_property(blade, ^"scale", Vector3(1.0, 0.05, 1.0), 0.25).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(material, ^"albedo_color:a", 0.0, 0.25).set_ease(Tween.EASE_IN)
	tween.tween_callback(blade.queue_free)
