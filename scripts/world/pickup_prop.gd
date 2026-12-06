class_name PickupProp
extends Node3D
## Objeto comum do cenário que o herói pode pegar e transformar (lata, saco de lixo, placa).
## Não tem física: fica parado no chão até ser pego.

enum Kind { CAN, TRASH_BAG, SIGN }

@export var kind: Kind = Kind.CAN

var held: bool = false

var _ring: MeshInstance3D
var _prompt: Label3D


func _ready() -> void:
	add_to_group(&"pickups")
	var mesh_instance := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	match kind:
		Kind.CAN:
			var can := CylinderMesh.new()
			can.top_radius = 0.07
			can.bottom_radius = 0.07
			can.height = 0.22
			mesh_instance.mesh = can
			mesh_instance.position.y = 0.11
			material.albedo_color = Color(0.85, 0.2, 0.25)
			material.metallic = 0.6
			material.roughness = 0.35
		Kind.TRASH_BAG:
			var bag := SphereMesh.new()
			bag.radius = 0.24
			bag.height = 0.42
			mesh_instance.mesh = bag
			mesh_instance.position.y = 0.2
			material.albedo_color = Color(0.12, 0.13, 0.16)
			material.roughness = 0.5
		Kind.SIGN:
			var plate := BoxMesh.new()
			plate.size = Vector3(0.5, 0.34, 0.04)
			mesh_instance.mesh = plate
			mesh_instance.position.y = 0.17
			mesh_instance.rotation.x = -0.35
			material.albedo_color = Color(1.0, 0.8, 0.15)
	mesh_instance.material_override = material
	add_child(mesh_instance)
	# Brilho no chão para o jogador achar o objeto de longe.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.4
	torus.rings = 20
	torus.ring_segments = 4
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(0.35, 0.92, 1.0, 0.55)
	torus.material = glow
	ring.mesh = torus
	ring.name = &"Ring"
	ring.position.y = 0.03
	ring.scale.y = 0.2
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = not held
	add_child(ring)
	_ring = ring
	_prompt = Label3D.new()
	_prompt.name = &"Prompt"
	_prompt.position.y = 0.95
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.font_size = 48
	_prompt.outline_size = 14
	_prompt.pixel_size = 0.0055
	_prompt.modulate = Color(0.55, 0.96, 1.0)
	_prompt.outline_modulate = Color(0.04, 0.05, 0.1)
	add_child(_prompt)
	_prompt.hide()


func set_prompt(text: String) -> void:
	_prompt.text = text
	_prompt.visible = not text.is_empty()


func set_held(value: bool) -> void:
	held = value
	# Pode ser chamado antes do _ready: o anel nasce já com `held` em conta.
	if _ring:
		_ring.visible = not value
