class_name RealityRift
extends CanvasLayer

# Ruptura do estalo: efeito de tela que parte dos dedos do herói a cada estalo. Cada poder
# tem a sua forma (ver shaders/reality_rift.gdshader). Só visual; não mexe no tempo nem
# no jogo. Chamado pelo grupo "reality_rift" no instante do clique dos dedos.

const GROUP: StringName = &"reality_rift"
enum Shape { SHIFT, TIME_STOP, TRANSFORM, EXILE, ANTIGRAVITY, ECHO, CUT, RINGS, SLASH }
## Forma, duração (s reais) e força por tipo de estalo. O que não está aqui usa a onda fraca.
const KINDS: Dictionary[StringName, Array] = {
	&"shift": [Shape.SHIFT, 0.92, 1.25],
	&"pause": [Shape.TIME_STOP, 0.5, 1.0],
	&"transform": [Shape.TRANSFORM, 0.9, 1.0],
	&"revert": [Shape.TRANSFORM, 0.6, 0.6],
	&"banish": [Shape.EXILE, 0.75, 1.0],
	&"invert": [Shape.ANTIGRAVITY, 1.1, 1.0],
	&"echo": [Shape.ECHO, 0.65, 1.0],
	&"mark": [Shape.ECHO, 0.5, 0.6],
	&"teleport": [Shape.CUT, 0.4, 1.0],
	&"blink": [Shape.CUT, 0.35, 1.0],
	&"swap": [Shape.CUT, 0.45, 1.2],
	&"dimension_cut": [Shape.SLASH, 0.72, 1.0],
	&"point_snap": [Shape.RINGS, 0.6, 1.0],
}
const DEFAULT_KIND: Array = [Shape.SHIFT, 0.7, 0.7]
## Parar o Tempo: a onda trava neste ponto enquanto o tempo estiver parado.
const HOLD_AT: float = 0.18
const MAX_CENTERS: int = 8

var _rect: ColorRect
var _material: ShaderMaterial
var _playing: bool = false
var _progress: float = 0.0
var _length: float = 0.6
var _holding: bool = false
var _releasing: bool = false
var _last_usec: int = 0
var _player: PlayerController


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


## Dispara o efeito do estalo `kind` a partir de `world_position` (ponta dos dedos).
func burst(world_position: Vector3, tint: Color, kind: StringName = &"", angle: float = 0.0) -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as PlayerController
	# Soltar o tempo: a onda travada fecha de volta.
	if kind == &"resume":
		release()
		return
	var setup: Array = KINDS.get(kind, DEFAULT_KIND)
	var shape: Shape = setup[0]
	# A coluna da Transformação nasce no corpo do herói, não na mão.
	if shape == Shape.TRANSFORM and _player:
		world_position = _player.global_position + Vector3.UP
	var size := get_viewport().get_visible_rect().size
	_material.set_shader_parameter(&"cut_angle", angle)
	_material.set_shader_parameter(&"mode", shape)
	_material.set_shader_parameter(&"center", _to_screen(world_position))
	_material.set_shader_parameter(&"aspect", size.x / maxf(size.y, 1.0))
	_material.set_shader_parameter(&"tint", Vector3(tint.r, tint.g, tint.b))
	_material.set_shader_parameter(&"seed", randf() * 10.0)
	_material.set_shader_parameter(&"strength", setup[2])
	if shape == Shape.EXILE:
		_set_exile_centers(world_position)
	_length = setup[1]
	_progress = 0.0
	_holding = shape == Shape.TIME_STOP
	_releasing = false
	_playing = true
	_last_usec = Time.get_ticks_usec()
	_material.set_shader_parameter(&"progress", 0.0)
	_rect.show()


## Fecha a onda travada do Parar o Tempo.
func release() -> void:
	if _playing and _holding:
		_holding = false
		_releasing = true


func is_playing() -> bool:
	return _playing


func _process(_delta: float) -> void:
	if not _playing:
		return
	var now := Time.get_ticks_usec()
	var step := (now - _last_usec) / 1_000_000.0 / _length
	_last_usec = now
	if _releasing:
		_progress -= step * 1.6
		if _progress <= 0.0:
			_stop()
			return
	else:
		_progress += step
		if _holding:
			_progress = minf(_progress, HOLD_AT)
			# O tempo voltou sem estalo (fim do prazo, golpe no meio): fecha sozinha.
			if _progress >= HOLD_AT and _player and not _player.is_time_stopped():
				release()
		elif _progress >= 1.0:
			_stop()
			return
	_material.set_shader_parameter(&"progress", _progress)


func _stop() -> void:
	_playing = false
	_holding = false
	_releasing = false
	_rect.hide()


func _to_screen(world_position: Vector3) -> Vector2:
	var viewport := get_viewport()
	var size := viewport.get_visible_rect().size
	var camera := viewport.get_camera_3d()
	if not camera or camera.is_position_behind(world_position) or size.x <= 0.0 or size.y <= 0.0:
		return Vector2(0.5, 0.5)
	return (camera.unproject_position(world_position) / size).clamp(Vector2.ZERO, Vector2.ONE)


# Um rasgo por exilado à vista; sem nenhum (o estalo trouxe todos de volta), rasga nos dedos.
func _set_exile_centers(fallback: Vector3) -> void:
	var points := PackedVector2Array()
	var camera := get_viewport().get_camera_3d()
	for enemy: Node in get_tree().get_nodes_in_group(&"enemies"):
		var body := enemy as Node3D
		var lock := enemy.get_node_or_null(^"PlaneLock") as PlaneLock
		if points.size() >= MAX_CENTERS or not body or not lock or not lock.is_drawn():
			continue
		var at := body.global_position + Vector3.UP * 0.9
		if camera and not camera.is_position_behind(at):
			points.append(_to_screen(at))
	if points.is_empty():
		points.append(_to_screen(fallback))
	var count := points.size()
	points.resize(MAX_CENTERS)
	_material.set_shader_parameter(&"centers", points)
	_material.set_shader_parameter(&"center_count", count)
