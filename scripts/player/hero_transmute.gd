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

var held: PickupProp

@onready var _player := get_parent() as PlayerController
@onready var _facing := _player.get_node(^"Visual") as Node3D

var _center: Vector3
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


func _effect_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = effect_color
	return material


func _show_effect(form: AttackData) -> void:
	var material := _effect_material()
	var effect := MeshInstance3D.new()
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_player.get_parent().add_child(effect)
	var where := _facing.global_transform
	var size := form.hitbox_size
	var center := where.origin + where.basis * Vector3(form.hitbox_offset.x, form.hitbox_offset.y, -form.hitbox_offset.z)
	var tween := effect.create_tween().set_ignore_time_scale(true)
	match form.id:
		&"transmute_blade":
			# Lâmina de energia presa ao herói, varrendo de um lado ao outro.
			var blade := BoxMesh.new()
			blade.size = Vector3(0.12, 0.5, size.z)
			blade.material = material
			effect.mesh = blade
			var pivot := Node3D.new()
			_player.get_parent().add_child(pivot)
			effect.reparent(pivot)
			pivot.global_transform = Transform3D(where.basis.orthonormalized(), where.origin + Vector3.UP * 1.0)
			effect.position = Vector3(0, 0, -size.z * 0.5)
			pivot.rotation.y += deg_to_rad(95.0)
			tween.tween_property(pivot, ^"rotation:y", pivot.rotation.y - deg_to_rad(190.0), 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(material, ^"albedo_color:a", 0.0, 0.15)
			tween.tween_callback(pivot.queue_free)
		&"transmute_burst":
			var sphere := SphereMesh.new()
			sphere.radius = 0.5
			sphere.height = 1.0
			sphere.material = material
			effect.mesh = sphere
			effect.global_position = center
			effect.scale = Vector3.ONE * 0.4
			tween.set_parallel()
			tween.tween_property(effect, ^"scale", Vector3.ONE * maxf(size.x, size.z), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(material, ^"albedo_color:a", 0.0, 0.28)
			tween.chain().tween_callback(effect.queue_free)
		_:
			# Feixe: uma coluna de luz da mão até o fim do alcance, que afina e some.
			var beam := BoxMesh.new()
			beam.size = Vector3(1.0, 1.0, size.z)
			beam.material = material
			effect.mesh = beam
			effect.global_transform = Transform3D(where.basis.orthonormalized(), center)
			effect.scale = Vector3(size.x * 0.55, size.x * 0.55, 1.0)
			tween.set_parallel()
			tween.tween_property(effect, ^"scale", Vector3(0.02, 0.02, 1.0), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tween.tween_property(material, ^"albedo_color:a", 0.0, 0.32)
			tween.chain().tween_callback(effect.queue_free)
