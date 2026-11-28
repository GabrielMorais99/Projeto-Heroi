class_name RealityRift
extends CanvasLayer

# Ruptura do estalo: efeito de tela que parte dos dedos do herói a cada estalo (troca de
# dimensão, poderes). Só visual; não mexe no tempo nem no jogo. Chamado pelo grupo
# "reality_rift" no instante do clique dos dedos.

const GROUP: StringName = &"reality_rift"

## Duração da onda (s, tempo real: ignora câmera lenta e hitstop).
@export var duration: float = 0.8
## Estalos de troca de dimensão são mais fortes que os dos poderes.
@export var shift_strength: float = 1.25
@export var edit_strength: float = 0.8

var _rect: ColorRect
var _material: ShaderMaterial
var _started_usec: int = -1
var _length: float = 0.6


func _ready() -> void:
	layer = 3
	add_to_group(GROUP)
	# Cópia nova da tela: sem ela o shader leria o quadro de antes do filtro da dimensão.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(copy)
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/reality_rift.gdshader")
	_rect = ColorRect.new()
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.material = _material
	_rect.hide()


## Dispara a onda a partir de `world_position` (ponta dos dedos). `strong` = troca de dimensão.
func burst(world_position: Vector3, tint: Color, strong: bool = false) -> void:
	var viewport := get_viewport()
	var size := viewport.get_visible_rect().size
	var center := Vector2(0.5, 0.5)
	var camera := viewport.get_camera_3d()
	if camera and not camera.is_position_behind(world_position) and size.x > 0.0 and size.y > 0.0:
		center = (camera.unproject_position(world_position) / size).clamp(Vector2.ZERO, Vector2.ONE)
	_material.set_shader_parameter(&"center", center)
	_material.set_shader_parameter(&"aspect", size.x / maxf(size.y, 1.0))
	_material.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
	_material.set_shader_parameter(&"seed", randf() * 10.0)
	_material.set_shader_parameter(&"strength", shift_strength if strong else edit_strength)
	_material.set_shader_parameter(&"progress", 0.0)
	_length = duration * (1.15 if strong else 1.0)
	_started_usec = Time.get_ticks_usec()
	_rect.show()


func is_playing() -> bool:
	return _started_usec >= 0


func _process(_delta: float) -> void:
	if _started_usec < 0:
		return
	var progress := (Time.get_ticks_usec() - _started_usec) / 1_000_000.0 / _length
	if progress >= 1.0:
		_started_usec = -1
		_rect.hide()
		return
	_material.set_shader_parameter(&"progress", progress)
