class_name CameraDrone
extends Node3D

const TOON := preload("res://shaders/toon.gdshader")
const SPARKLE := preload("res://shaders/flash_sparkle.gdshader")
const MAX_SPEED: float = 9.0
const FLIGHT_RESPONSE: float = 4.0
const MAX_BANK: float = deg_to_rad(15.0)
const FLASH_DURATION_USEC: int = 150_000
const FLASH_COOLDOWN_USEC: int = 250_000

## Disparou um flash (o telão ao vivo corta para quem fotografou).
signal flashed

## Escala do drone inteiro: maior que um drone de verdade, para ler ao fundo da luta.
@export var size: float = 1.35

var _body: Node3D
var _gimbal: Node3D
var _rotors: Array[MeshInstance3D] = []
var _on_air: MeshInstance3D
var _flash_light: OmniLight3D
var _flash_quad: MeshInstance3D
var _blink_time: float = 0.0
var _flash_at: int = -FLASH_COOLDOWN_USEC
var _paused_at: int
var _flash_spin: float = 0.0


func _ready() -> void:
	var shell := _toon(Color("#b6c7da"))
	var trim := _toon(Color("#384456"))
	_body = Node3D.new()
	add_child(_body)
	# Só o corpo projeta sombra; braços, rotores e casulo são pequenos demais para isso.
	var hull := _box(_body, Vector3.ZERO, Vector3(0.5, 0.12, 0.5), shell)
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var disk := CylinderMesh.new()
	disk.top_radius = 0.15
	disk.bottom_radius = 0.15
	disk.height = 0.02
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var direction := Vector3(x, 0.0, z).normalized()
			var arm := _box(_body, direction * 0.25, Vector3(0.07, 0.06, 0.42), shell)
			arm.rotation.y = atan2(direction.x, direction.z)
			var rotor := _mesh(_body, direction * 0.44 + Vector3.UP * 0.06, disk, trim)
			_box(rotor, Vector3.UP * 0.012, Vector3(0.26, 0.008, 0.045), shell)
			_rotors.append(rotor)

	_gimbal = Node3D.new()
	_gimbal.position = Vector3(0.0, -0.13, -0.16)
	add_child(_gimbal)
	_box(_gimbal, Vector3.ZERO, Vector3(0.23, 0.15, 0.22), trim)
	var lens := CylinderMesh.new()
	lens.top_radius = 0.068
	lens.bottom_radius = 0.068
	lens.height = 0.036
	var lens_position := Vector3(0.0, 0.0, -0.125)
	_mesh(_gimbal, lens_position, lens, _toon(Color("#131c2b"))).rotation.x = -PI * 0.5
	_on_air = _box(_gimbal, Vector3(0.087, 0.037, -0.113),
			Vector3(0.026, 0.022, 0.012), _toon(Color("#ff263a"), true))

	_flash_light = OmniLight3D.new()
	_flash_light.name = "FlashLight"
	_flash_light.position = lens_position + Vector3.FORWARD * 0.03
	_flash_light.light_color = Color("#e0edff")
	# Alcança a luta: o drone voa a 8–12 m do foco.
	_flash_light.omni_range = 12.0
	_flash_light.shadow_enabled = false
	_flash_light.hide()
	_gimbal.add_child(_flash_light)

	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	var sparkle := ShaderMaterial.new()
	sparkle.shader = SPARKLE
	_flash_quad = _mesh(_gimbal, _flash_light.position, quad, sparkle)
	_flash_quad.name = "FlashQuad"
	# Reposicionado no _process: sem interpolação de física, para não atrasar nem tremer.
	_flash_quad.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_flash_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flash_quad.hide()


func fly_to(target: Vector3, look_at_point: Vector3, delta: float) -> void:
	var dist := global_position.distance_to(target)
	var step := minf(dist * (1.0 - exp(-FLIGHT_RESPONSE * delta)), MAX_SPEED * delta)
	var motion := global_position.direction_to(target) * step
	global_position += motion

	var aim := look_at_point - global_position
	if Vector2(aim.x, aim.z).length_squared() > 0.000001:
		global_basis = Basis(Vector3.UP, atan2(-aim.x, -aim.z)).scaled(Vector3.ONE * size)
	aim = to_local(look_at_point) - _gimbal.position
	_gimbal.rotation.y = atan2(-aim.x, -aim.z)
	_gimbal.rotation.x = atan2(aim.y, Vector2(aim.x, aim.z).length())

	if delta > 0.0:
		var local_velocity := global_basis.orthonormalized().inverse() * motion / (MAX_SPEED * delta)
		var bank := Vector3(local_velocity.z, 0.0, -local_velocity.x).limit_length()
		_body.rotation = _body.rotation.lerp(bank * MAX_BANK, 1.0 - exp(-8.0 * delta))


func flash() -> void:
	var now := Time.get_ticks_usec()
	if now - _flash_at < FLASH_COOLDOWN_USEC:
		return
	_flash_at = now
	_flash_spin = randf_range(-0.35, 0.35)
	_flash_light.show()
	_flash_quad.show()
	_update_flash(now)
	flashed.emit()


## Ponto de vista da lente, para o telão ao vivo: −Z para onde o casulo aponta, sem
## escala. Fica meio metro à frente da lente, fora do próprio drone e da estrela do flash.
func lens_transform() -> Transform3D:
	# Interpolada: o mundo da transmissão é desenhado interpolado (física a 120 Hz), e a
	# câmera fora de fase com ele tremeria no dash.
	var lens := _gimbal.get_global_transform_interpolated().orthonormalized()
	return Transform3D(lens.basis, lens * Vector3(0.0, 0.0, -0.7))


func _process(delta: float) -> void:
	_blink_time = fposmod(_blink_time + delta, 1.0)
	_on_air.visible = _blink_time < 0.5
	for i: int in range(_rotors.size()):
		_rotors[i].rotate_y((1.0 if i % 2 == 0 else -1.0) * 28.0 * delta)
	if _flash_light.visible:
		_update_flash(Time.get_ticks_usec())


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED:
			_paused_at = Time.get_ticks_usec()
		NOTIFICATION_UNPAUSED:
			_flash_at += Time.get_ticks_usec() - _paused_at


func _update_flash(now: int) -> void:
	var progress := float(now - _flash_at) / FLASH_DURATION_USEC
	if progress >= 1.0:
		_flash_light.light_energy = 0.0
		_flash_light.hide()
		_flash_quad.hide()
		return

	# Flash de câmera: estoura no máximo no primeiro quadro e apaga depressa.
	var fade := pow(1.0 - progress, 1.5)
	_flash_light.light_energy = 6.0 * fade
	var spark := 1.6 * fade
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var billboard := camera.global_basis.orthonormalized() * Basis(Vector3.BACK, _flash_spin)
		_flash_quad.global_transform = Transform3D(billboard.scaled(Vector3.ONE * spark),
				_flash_light.global_position)


func _toon(color: Color, unlit: bool = false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TOON
	material.set_shader_parameter(&"albedo", color)
	material.set_shader_parameter(&"scenery", true)
	material.set_shader_parameter(&"unlit", unlit)
	# Sem combat_signal: na Silhueta esse canal é do aviso de golpe e do piscar de dano.
	return material


func _box(parent: Node3D, at: Vector3, size: Vector3, material: ShaderMaterial) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _mesh(parent, at, box, material)


func _mesh(parent: Node3D, at: Vector3, mesh: Mesh, material: ShaderMaterial) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
