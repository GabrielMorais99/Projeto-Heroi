class_name HeroTransmute
extends Node
## O herói pega um objeto qualquer do cenário e, num estalo, transforma-o em outra coisa
## para atacar: um feixe de energia, uma lâmina que varre em volta ou uma explosão.
## As formas são dados (AttackData em data/combat/transmute): `hitbox_size` e
## `hitbox_offset` dizem a área atingida; o `id` escolhe o efeito visual.

@export var forms: Array[AttackData] = []
@export var sword: SwordData
@export var sword_key: Key = KEY_B
@export var action_key: Key = KEY_G
@export var pickup_reach: float = 2.4
## Objetos espalhados em volta de onde o herói nasce, e de quanto em quanto tempo um novo
## aparece depois de um ser usado.
@export var prop_count: int = 10
@export var scatter_radius: float = 13.0
@export var respawn_delay: float = 6.0
@export var effect_color: Color = Color(0.45, 0.95, 1.0)
@export var secondary_color: Color = Color(0.62, 0.52, 1.0)

var held: PickupProp

@onready var _player := get_parent() as PlayerController
@onready var _facing := _player.get_node(^"Visual") as Node3D

var _center: Vector3
var _arc_shader: Shader
var _props: Array[PickupProp] = []
var _prompted: PickupProp
var _converting: bool = false
@onready var _visual := _player.get_node_or_null(^"Visual/Model/Hero") as HeroVisual


func _ready() -> void:
	get_tree().node_added.connect(_track_prop)
	get_tree().node_removed.connect(_untrack_prop)
	# Objetos da própria cena já entraram na árvore antes deste nó escutar: recolhe-os depois
	# que todos ficarem prontos.
	_track_scene_props.call_deferred()
	_center = _player.global_position
	_scatter.call_deferred()


func _scatter() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i in prop_count:
		_spawn_prop()


func _spawn_prop() -> void:
	if not is_inside_tree():
		return
	var prop := PickupProp.new()
	prop.kind = randi() % PickupProp.Kind.size() as PickupProp.Kind
	_player.get_parent().add_child(prop)
	var angle := randf() * TAU
	var distance := randf_range(3.0, scatter_radius)
	var above := _center + Vector3(cos(angle) * distance, 6.0, sin(angle) * distance)
	var query := PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 20.0, 1)
	var found := _player.get_world_3d().direct_space_state.intersect_ray(query)
	prop.global_position = found["position"] if found else Vector3(above.x, _center.y, above.z)
	prop.rotation.y = randf() * TAU


func _track_scene_props() -> void:
	for prop: Node in get_tree().get_nodes_in_group(&"pickups"):
		_track_prop(prop)


func _track_prop(node: Node) -> void:
	if node is PickupProp and not _props.has(node):
		_props.append(node)


func _untrack_prop(node: Node) -> void:
	if node is PickupProp:
		_props.erase(node)
		if node == _prompted:
			_prompted = null
		if node == held:
			held = null


func _process(_delta: float) -> void:
	if not is_instance_valid(held):
		_set_prompt(null if _player.health.is_dead() else _nearest_prop())
		return
	if _visual:
		held.global_position = _visual.hand_position()
	else:
		held.global_position = _player.global_position + _facing.global_basis * Vector3(0.32, 0.95, -0.25)
	held.rotation.y += 0.05


func _set_prompt(prop: PickupProp) -> void:
	if prop == _prompted:
		return
	if is_instance_valid(_prompted):
		_prompted.set_prompt("")
	_prompted = prop
	if prop:
		prop.set_prompt("G pegar · B espada")


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo or _player.health.is_dead() or _converting:
		return
	if key.physical_keycode == sword_key:
		if sword and (is_instance_valid(held) or _pick_nearest()):
			_convert_sword()
	elif key.physical_keycode == action_key:
		if is_instance_valid(held):
			_transmute()
		else:
			_pick_nearest()
	else:
		return
	get_viewport().set_input_as_handled()


func _nearest_prop() -> PickupProp:
	var best: PickupProp
	var best_distance := pickup_reach * pickup_reach
	for prop in _props:
		if prop.held or prop.is_queued_for_deletion():
			continue
		var distance := prop.global_position.distance_squared_to(_player.global_position)
		if distance <= best_distance:
			best = prop
			best_distance = distance
	return best


func _pick_nearest() -> bool:
	held = _nearest_prop()
	if not held:
		return false
	_set_prompt(null)
	held.set_held(true)
	_player.reality_snap.emit(&"pick")
	return true


func _convert_sword() -> void:
	_converting = true
	var delay := _visual.prepare_sword_snap(sword.id) if _visual else 0.0
	if delay > 0.0:
		await get_tree().create_timer(delay, false, false, true).timeout
	_converting = false
	if not is_instance_valid(held) or _player.health.is_dead():
		return
	_consume_prop()
	_player.equip_sword(sword)
	_player.reality_snap.emit(sword.id)


func _consume_prop() -> void:
	held.queue_free()
	held = null
	get_tree().create_timer(respawn_delay, false).timeout.connect(_spawn_prop)


func _transmute() -> void:
	if forms.is_empty():
		return
	var form: AttackData = forms.pick_random()
	_consume_prop()
	_player.reality_snap.emit(form.id)
	_show_effect(form)
	_strike(form)


# Área atingida: uma caixa à frente do herói, nos eixos do golpe (Z = frente).
func _strike(form: AttackData) -> void:
	var where := _facing.global_transform
	var layer := Dimension.layer
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = (_player.get_node(^"AttackRunner") as AttackRunner).target_mask
	area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = form.hitbox_size
	shape.shape = box
	area.add_child(shape)
	_player.get_parent().add_child(area)
	area.global_transform = where
	area.position += where.basis * Vector3(form.hitbox_offset.x, form.hitbox_offset.y, -form.hitbox_offset.z)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var landed := 0
	for found: Area3D in area.get_overlapping_areas():
		var target := found as Hurtbox
		if not target or _player.is_ancestor_of(target):
			continue
		if form.id == &"transmute_shrink":
			if target.layer == layer:
				_shrink(target.get_parent() as Node3D, form.hitstun_frames / 60.0)
				landed += 1
			continue
		var hit := HitData.new()
		hit.attack = form
		hit.attacker = _player
		hit.layer = layer
		hit.damage = form.damage * _player.damage_multiplier
		hit.hitstun = form.hitstun_frames / 60.0
		hit.knockback_world = where.basis * Vector3(form.knockback.x, form.knockback.y, -form.knockback.z)
		if target.receive_hit(hit):
			landed += 1
			_player.attack_hit.emit(form, target)
	area.queue_free()
	if landed > 0:
		TimeControl.hitstop(form.hitstop_frames / 60.0)


# Transforma o inimigo num bonequinho: fica pequeno e parado por um tempo, depois volta.
func _shrink(body: Node3D, duration: float) -> void:
	if not body:
		return
	var edit := body.get_node_or_null(^"EditTarget") as EditTarget
	var visual := body.get_node_or_null(^"Visual") as Node3D
	if edit:
		edit.freeze(duration)
	if visual:
		var tween := visual.create_tween()
		tween.tween_property(visual, ^"scale", Vector3.ONE * 0.28, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(maxf(duration - 0.4, 0.1))
		tween.tween_property(visual, ^"scale", Vector3.ONE, 0.2)


func _effect_material(tint: Color = effect_color, billboard: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if billboard:
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.billboard_keep_scale = true
		material.vertex_color_use_as_albedo = true
	material.albedo_color = tint
	return material


func _get_arc_shader() -> Shader:
	if _arc_shader == null:
		_arc_shader = Shader.new()
		_arc_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 color : source_color = vec4(0.45, 0.95, 1.0, 0.9);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	float tail_cut = smoothstep(progress * 1.15 - 0.15, progress * 1.15 + 0.35, UV.x);
	float edge = sin(UV.y * 3.14159265);
	float tip = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.88, UV.x);
	float fade = 1.0 - smoothstep(0.62, 1.0, progress);
	ALBEDO = color.rgb * (0.8 + 0.45 * edge);
	ALPHA = color.a * tail_cut * tip * edge * fade;
}
"""
	return _arc_shader


func _build_arc_mesh(arc_angle: float, half_width: float, direction: float, material: Material, segments: int = 28) -> ImmediateMesh:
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


func _build_ring_mesh(half_width: float, material: Material, segments: int = 32) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, material)
	for s in segments + 1:
		var t := float(s) / float(segments)
		var angle := t * TAU
		var ca := cos(angle)
		var sa := sin(angle)
		mesh.surface_set_uv(Vector2(t, 0.0))
		mesh.surface_add_vertex(Vector3(ca * (1.0 + half_width), 0.0, -sa * (1.0 + half_width)))
		mesh.surface_set_uv(Vector2(t, 1.0))
		mesh.surface_add_vertex(Vector3(ca * (1.0 - half_width), 0.0, -sa * (1.0 - half_width)))
	mesh.surface_end()
	return mesh


func _spawn_star(origin: Vector3, tint: Color, max_scale: float, duration: float) -> void:
	var material := _effect_material(tint, true)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	var rays: Array[Array] = [
		[Vector3.RIGHT, 1.0, 0.12],
		[Vector3.UP, 1.0, 0.12],
		[Vector3(0.7071, 0.7071, 0.0), 0.5, 0.06],
		[Vector3(-0.7071, 0.7071, 0.0), 0.5, 0.06],
	]
	for ray: Array in rays:
		var dir: Vector3 = ray[0]
		var length: float = ray[1]
		var half_w: float = ray[2]
		var perp := Vector3(-dir.y, dir.x, 0.0) * half_w
		for tip: Vector3 in [dir * length, -dir * length]:
			mesh.surface_set_color(Color(1.0, 1.0, 1.0, 1.0))
			mesh.surface_add_vertex(Vector3.ZERO)
			mesh.surface_set_color(Color(1.0, 1.0, 1.0, 0.35))
			mesh.surface_add_vertex(perp)
			mesh.surface_set_color(Color(1.0, 1.0, 1.0, 0.0))
			mesh.surface_add_vertex(tip)
			mesh.surface_set_color(Color(1.0, 1.0, 1.0, 1.0))
			mesh.surface_add_vertex(Vector3.ZERO)
			mesh.surface_set_color(Color(1.0, 1.0, 1.0, 0.0))
			mesh.surface_add_vertex(tip)
			mesh.surface_set_color(Color(1.0, 1.0, 1.0, 0.35))
			mesh.surface_add_vertex(-perp)
	mesh.surface_end()
	var star := MeshInstance3D.new()
	star.mesh = mesh
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_player.get_parent().add_child(star)
	star.global_position = origin
	star.scale = Vector3.ONE * max_scale * 0.2
	var tween := star.create_tween().set_ignore_time_scale(true).set_parallel()
	tween.tween_property(star, ^"scale", Vector3.ONE * max_scale, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(material, ^"albedo_color:a", 0.0, duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.chain().tween_callback(star.queue_free)


func _show_effect(form: AttackData) -> void:
	var where := _facing.global_transform
	var size := form.hitbox_size
	var center := where.origin + where.basis * Vector3(form.hitbox_offset.x, form.hitbox_offset.y, -form.hitbox_offset.z)
	match form.id:
		&"transmute_blade":
			# Arco de corte afiado varrendo à frente do herói com cauda que dissolve.
			var pivot := Node3D.new()
			_player.get_parent().add_child(pivot)
			pivot.global_transform = Transform3D(where.basis.orthonormalized(), where.origin + Vector3.UP * 1.1)
			pivot.rotate_object_local(Vector3.FORWARD, deg_to_rad(14.0))
			var material := ShaderMaterial.new()
			material.shader = _get_arc_shader()
			material.set_shader_parameter(&"color", Color(effect_color.r, effect_color.g, effect_color.b, 0.95))
			material.set_shader_parameter(&"progress", 0.0)
			var slash := MeshInstance3D.new()
			slash.mesh = _build_arc_mesh(deg_to_rad(210.0), 0.1, 1.0, material, 32)
			slash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(slash)
			var radius := maxf(size.x, size.z) * 0.48
			slash.rotation.y = deg_to_rad(-85.0)
			slash.scale = Vector3(radius * 0.72, 1.0, radius * 0.72)
			var tween := pivot.create_tween().set_ignore_time_scale(true).set_parallel()
			tween.tween_property(slash, ^"scale", Vector3(radius, 1.0, radius), 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tween.tween_property(slash, ^"rotation:y", deg_to_rad(95.0), 0.24).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tween.tween_property(material, ^"shader_parameter/progress", 1.0, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tween.chain().tween_callback(pivot.queue_free)
			_spawn_star(where.origin + Vector3.UP * 1.1, effect_color, 1.2, 0.18)
		&"transmute_burst":
			# Explosão em camadas: dois anéis de choque inclinados + clarão estrelado no centro.
			var max_radius := maxf(size.x, size.z) * 0.55
			for i in 2:
				var ring_mat := _effect_material(effect_color if i == 0 else secondary_color)
				var ring := MeshInstance3D.new()
				ring.mesh = _build_ring_mesh(0.06 if i == 0 else 0.04, ring_mat)
				ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_player.get_parent().add_child(ring)
				ring.global_position = center
				ring.rotation = Vector3(0.25 if i == 0 else -0.55, randf() * TAU, -0.2 if i == 0 else 0.45)
				ring.scale = Vector3(0.35, 1.0, 0.35)
				var tween := ring.create_tween().set_ignore_time_scale(true).set_parallel()
				tween.tween_property(ring, ^"scale", Vector3(max_radius, 1.0, max_radius), 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
				tween.tween_property(ring_mat, ^"albedo_color:a", 0.0, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				tween.chain().tween_callback(ring.queue_free)
			_spawn_star(center, Color(0.8, 0.96, 1.0, 1.0), max_radius * 0.95, 0.24)
		&"transmute_shrink":
			# Compressão de realidade: dois anéis violeta que contraem para o centro.
			var start_radius := maxf(size.x, size.z) * 0.48
			for i in 2:
				var ring_mat := _effect_material(secondary_color if i == 0 else effect_color)
				var ring := MeshInstance3D.new()
				ring.mesh = _build_ring_mesh(0.035, ring_mat)
				ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_player.get_parent().add_child(ring)
				ring.global_position = center + Vector3.UP * (0.25 * i - 0.1)
				ring.rotation = Vector3(0.18 if i == 0 else -0.22, randf() * TAU, 0.0)
				ring.scale = Vector3(start_radius * (1.0 - 0.18 * i), 1.0, start_radius * (1.0 - 0.18 * i))
				var tween := ring.create_tween().set_ignore_time_scale(true).set_parallel()
				tween.tween_property(ring, ^"scale", Vector3(0.18, 1.0, 0.18), 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
				tween.tween_property(ring_mat, ^"albedo_color:a", 0.0, 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
				tween.chain().tween_callback(ring.queue_free)
			_spawn_star(center, secondary_color, 1.4, 0.24)
		_:
			# Feixe em camadas: cilindro externo azul-violeta + núcleo fino ciano-branco.
			var root := Node3D.new()
			_player.get_parent().add_child(root)
			root.global_transform = Transform3D(where.basis.orthonormalized(), center)
			var outer_mat := _effect_material(Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.72))
			var outer_mesh := CylinderMesh.new()
			outer_mesh.top_radius = size.x * 0.38
			outer_mesh.bottom_radius = size.x * 0.38
			outer_mesh.height = size.z
			outer_mesh.radial_segments = 16
			outer_mesh.material = outer_mat
			var outer := MeshInstance3D.new()
			outer.mesh = outer_mesh
			outer.rotation.x = PI * 0.5
			outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(outer)
			var core_mat := _effect_material(Color(0.85, 0.98, 1.0, 1.0))
			var core_mesh := CylinderMesh.new()
			core_mesh.top_radius = size.x * 0.14
			core_mesh.bottom_radius = size.x * 0.14
			core_mesh.height = size.z
			core_mesh.radial_segments = 12
			core_mesh.material = core_mat
			var core := MeshInstance3D.new()
			core.mesh = core_mesh
			core.rotation.x = PI * 0.5
			core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(core)
			var tween := root.create_tween().set_ignore_time_scale(true).set_parallel()
			tween.tween_property(outer, ^"scale", Vector3(0.02, 1.0, 0.02), 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
			tween.tween_property(outer_mat, ^"albedo_color:a", 0.0, 0.32)
			tween.tween_property(core, ^"scale", Vector3(0.01, 1.0, 0.01), 0.24).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
			tween.tween_property(core_mat, ^"albedo_color:a", 0.0, 0.24)
			tween.chain().tween_callback(root.queue_free)
			_spawn_star(where.origin + where.basis * Vector3(0.0, 1.1, -0.6), effect_color, 1.4, 0.22)
