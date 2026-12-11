class_name HeroFx
extends Node
## Efeitos de "realidade corrompida" e impacto em volta do herói:
## inimigo derrotado se desfaz em blocos de pixel; chutes geram arcos de energia e
## impactos estrelados na paleta azul-violeta/ciano.

## Um inimigo acabou de se desfazer.
signal dissolved

@export var block_count: int = 30
@export var block_size: float = 0.13
@export var palette: Array[Color] = [
	Color(0.95, 0.2, 0.85), Color(0.35, 0.92, 1.0), Color(1.0, 1.0, 1.0), Color(0.1, 0.08, 0.2),
]
@export var light_slash_color: Color = Color(0.5, 0.88, 1.0, 0.72)
@export var heavy_slash_color: Color = Color(0.64, 0.56, 1.0, 0.9)

var _mesh: BoxMesh
var _materials: Array[StandardMaterial3D] = []
var _slash_shader: Shader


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
		player.attack_hit.connect(_on_attack_hit)
		var attacks := player.get_node_or_null(^"AttackRunner") as AttackRunner
		if attacks:
			attacks.attack_started.connect(_on_attack_started.bind(player))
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
	var dissolve := _dissolve.bind(node)
	if node.has_signal(&"dissolving"):
		if not node.is_connected(&"dissolving", dissolve):
			node.connect(&"dissolving", dissolve)
	elif health and not health.died.is_connected(dissolve):
		health.died.connect(dissolve)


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
		host.add_child(block)
		# Blocos alinhados numa grade, como pixels do corpo.
		var cell := Vector3(randi_range(-2, 2), randi_range(0, height), randi_range(-1, 1)) * block_size
		block.global_position = origin + cell
		var drift := Vector3(randf_range(-1.0, 1.0), randf_range(0.4, 1.6), randf_range(-1.0, 1.0))
		var life := randf_range(0.45, 0.95)
		var tween := block.create_tween().set_parallel()
		tween.tween_property(block, ^"global_position", block.global_position + drift, life).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(block, ^"scale", Vector3.ZERO, life).set_delay(life * 0.35)
		tween.chain().tween_callback(block.queue_free)


func _is_heavy(attack: AttackData) -> bool:
	return attack.id in [&"heavy_1", &"launcher", &"air_heavy", &"light_3"] or attack.hitstop_frames >= 5


# Arco de rastro que acompanha o chute no instante do impacto.
func _on_attack_started(attack: AttackData, player: PlayerController) -> void:
	if not is_inside_tree() or not is_instance_valid(player):
		return
	var host := _fx_host(player)
	if not host:
		return
	var heavy := _is_heavy(attack)
	var color := heavy_slash_color if heavy else light_slash_color
	var arc_angle := deg_to_rad(175.0 if heavy else 130.0)
	var half_width := 0.055 if heavy else 0.036
	var radius := 1.32 if heavy else 1.02
	if attack.cuts_dimensions:
		radius = 3.2
		half_width = 0.09
		color = Color(0.84, 0.99, 1.0)
	elif attack.id.begins_with("sword_light_"):
		radius = 1.7
	var duration := 0.22 if heavy else 0.16
	var direction := -1.0 if attack.id in [&"light_2", &"air_light_2"] else 1.0
	var material := ShaderMaterial.new()
	material.shader = _get_slash_shader()
	material.set_shader_parameter(&"color", color)
	material.set_shader_parameter(&"progress", 0.0)
	var pivot := Node3D.new()
	var slash := MeshInstance3D.new()
	slash.mesh = _build_arc_mesh(arc_angle, half_width, direction, material)
	slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(slash)
	pivot.visible = false
	host.add_child(pivot)
	var height := 1.15 if heavy else 0.95
	slash.rotation.y = deg_to_rad(-40.0 * direction)
	slash.scale = Vector3(radius * 0.8, 1.0, radius * 0.8)
	var delay := maxf(0.0, (attack.startup_frames - 2) / AttackRunner.FRAMES_PER_SECOND)
	var tween := pivot.create_tween().set_ignore_time_scale(true)
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_callback(func() -> void:
		if not is_instance_valid(player):
			return
		var facing := player.get_node_or_null(^"Visual") as Node3D
		pivot.global_position = player.global_position + Vector3.UP * height
		pivot.global_basis = facing.global_basis if facing else player.global_basis
		# Inclina o arco conforme o golpe (lançador sobe, voadora desce, chutes laterais inclinam leve).
		match attack.id:
			&"launcher":
				pivot.rotate_object_local(Vector3.FORWARD, deg_to_rad(52.0))
			&"air_heavy":
				pivot.rotate_object_local(Vector3.RIGHT, deg_to_rad(40.0))
				pivot.rotate_object_local(Vector3.FORWARD, deg_to_rad(-35.0))
			&"heavy_1":
				pivot.rotate_object_local(Vector3.FORWARD, deg_to_rad(22.0))
			_:
				pivot.rotate_object_local(Vector3.FORWARD, deg_to_rad(14.0 * direction))
		pivot.visible = true
	)
	tween.tween_property(slash, ^"scale", Vector3(radius, 1.0, radius), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(slash, ^"rotation:y", slash.rotation.y + direction * deg_to_rad(115.0), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(material, ^"shader_parameter/progress", 1.0, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(pivot.queue_free)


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


# Clarão estrelado + anel de impacto no alvo quando o chute acerta.
func _on_attack_hit(attack: AttackData, target: Hurtbox) -> void:
	if not is_inside_tree() or not is_instance_valid(target):
		return
	var host := _fx_host(target)
	if not host:
		return
	var heavy := _is_heavy(attack)
	var hit_pos := target.global_position
	var tint := Color(0.74, 0.64, 1.0, 1.0) if heavy else Color(0.7, 0.96, 1.0, 0.95)
	_spawn_impact_star(host, hit_pos, tint, 0.85 if heavy else 0.5, 0.2 if heavy else 0.14)
	if heavy:
		_spawn_impact_ring(host, hit_pos, heavy_slash_color, 1.15, 0.22)


func _spawn_impact_star(host: Node, origin: Vector3, tint: Color, max_scale: float, duration: float) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_color = tint
	var star := MeshInstance3D.new()
	star.mesh = _build_star_mesh(material)
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(star)
	star.global_position = origin
	star.scale = Vector3.ONE * max_scale * 0.22
	var tween := star.create_tween().set_ignore_time_scale(true).set_parallel()
	tween.tween_property(star, ^"scale", Vector3.ONE * max_scale, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(material, ^"albedo_color:a", 0.0, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(star.queue_free)


func _spawn_impact_ring(host: Node, origin: Vector3, tint: Color, max_radius: float, duration: float) -> void:
	var material := ShaderMaterial.new()
	material.shader = _get_slash_shader()
	material.set_shader_parameter(&"color", tint)
	material.set_shader_parameter(&"progress", 0.0)
	var ring := MeshInstance3D.new()
	ring.mesh = _build_arc_mesh(deg_to_rad(300.0), 0.045, 1.0, material, 28)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(ring)
	ring.global_position = origin
	ring.rotation = Vector3(randf_range(-0.6, 0.6), randf() * TAU, randf_range(-0.6, 0.6))
	ring.scale = Vector3(0.25, 1.0, 0.25)
	var tween := ring.create_tween().set_ignore_time_scale(true).set_parallel()
	tween.tween_property(ring, ^"scale", Vector3(max_radius, 1.0, max_radius), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(material, ^"shader_parameter/progress", 1.0, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(ring.queue_free)


func _get_slash_shader() -> Shader:
	if _slash_shader == null:
		_slash_shader = Shader.new()
		_slash_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 color : source_color = vec4(0.5, 0.88, 1.0, 0.8);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float tail_cut = smoothstep(progress * 1.15 - 0.15, progress * 1.15 + 0.35, UV.x);
	float edge = sin(UV.y * 3.14159265);
	float tip = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.86, UV.x);
	float fade = 1.0 - smoothstep(0.6, 1.0, progress);
	ALBEDO = color.rgb * (0.8 + 0.45 * edge);
	ALPHA = color.a * tail_cut * tip * edge * fade;
}
"""
	return _slash_shader


func _build_arc_mesh(arc_angle: float, half_width: float, direction: float, material: Material, segments: int = 22) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, material)
	for s in segments + 1:
		var t := float(s) / float(segments)
		var angle := t * arc_angle * direction
		var taper := sin(t * PI) * pow(maxf(t, 0.001), 0.3)
		var w := half_width * taper
		var ca := cos(angle)
		var sa := sin(angle)
		mesh.surface_set_uv(Vector2(t, 0.0))
		mesh.surface_add_vertex(Vector3(ca * (1.0 + w), 0.0, -sa * (1.0 + w)))
		mesh.surface_set_uv(Vector2(t, 1.0))
		mesh.surface_add_vertex(Vector3(ca * (1.0 - w), 0.0, -sa * (1.0 - w)))
	mesh.surface_end()
	return mesh


func _build_star_mesh(material: Material) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	var rays: Array[Array] = [
		[Vector3.RIGHT, 1.0, 0.12],
		[Vector3.UP, 1.0, 0.12],
		[Vector3(0.7071, 0.7071, 0.0), 0.5, 0.06],
		[Vector3(-0.7071, 0.7071, 0.0), 0.5, 0.06],
	]
	var center_color := Color(1.0, 1.0, 1.0, 1.0)
	var mid_color := Color(1.0, 1.0, 1.0, 0.35)
	var tip_color := Color(1.0, 1.0, 1.0, 0.0)
	for ray: Array in rays:
		var dir: Vector3 = ray[0]
		var length: float = ray[1]
		var half_w: float = ray[2]
		var perp := Vector3(-dir.y, dir.x, 0.0) * half_w
		for tip: Vector3 in [dir * length, -dir * length]:
			mesh.surface_set_color(center_color)
			mesh.surface_add_vertex(Vector3.ZERO)
			mesh.surface_set_color(mid_color)
			mesh.surface_add_vertex(perp)
			mesh.surface_set_color(tip_color)
			mesh.surface_add_vertex(tip)
			mesh.surface_set_color(center_color)
			mesh.surface_add_vertex(Vector3.ZERO)
			mesh.surface_set_color(tip_color)
			mesh.surface_add_vertex(tip)
			mesh.surface_set_color(mid_color)
			mesh.surface_add_vertex(-perp)
	mesh.surface_end()
	return mesh
