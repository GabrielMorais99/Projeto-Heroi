class_name SurvivalPanel
extends Control
## Tela do modo de sobrevivência: letreiro do round, marcador do lugar do próximo round e o
## quadro de fim de transmissão. Só desenha: quem conta é o SurvivalDirector.

const INK := Color(0.03, 0.04, 0.06, 0.88)
const LIVE := Color(1.0, 0.25, 0.3)
const DIM := Color(0.7, 0.74, 0.82)
const GUIDE := Color(0.55, 0.78, 1.0)
const EXILE := Color(0.76, 0.55, 1.0)
const EDGE: float = 70.0
const TOP: float = 180.0

var _status: String = ""
var _hint: String = ""
var _marker: bool = false
var _marker_at: Vector3
var _marker_label: String = ""
var _marker_color: Color = GUIDE
var _title: String = ""
var _result: Dictionary = {}
var _restart_hint: String = ""
var _appear: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func set_status(text: String) -> void:
	if text != _status:
		_status = text
		queue_redraw()


func set_hint(text: String) -> void:
	if text != _hint:
		_hint = text
		queue_redraw()


func set_marker(active: bool, world_position: Vector3, label: String, color: Color = GUIDE) -> void:
	if active != _marker or color != _marker_color:
		queue_redraw()
	_marker = active
	_marker_at = world_position
	_marker_label = label
	_marker_color = color


func is_marker_active() -> bool:
	return _marker


func marker_label() -> String:
	return _marker_label


func show_results(title: String, result: Dictionary, restart_hint: String) -> void:
	_title = title
	_result = result
	_restart_hint = restart_hint
	_appear = 0.0
	queue_redraw()


func hide_results() -> void:
	_result = {}
	queue_redraw()


func has_results() -> bool:
	return not _result.is_empty()


func _process(delta: float) -> void:
	if not _result.is_empty() and _appear < 1.0:
		_appear = minf(1.0, _appear + delta * 3.0)
		queue_redraw()
	if _marker:
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	if _status != "":
		var width := font.get_string_size(_status, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 54.0
		var box := Rect2(Vector2((size.x - width) * 0.5, 112.0), Vector2(width, 32.0))
		draw_rect(box, INK)
		draw_rect(Rect2(box.position, Vector2(4.0, box.size.y)), LIVE)
		draw_circle(box.position + Vector2(22.0, 16.0), 5.0, LIVE)
		draw_string(font, box.position + Vector2(38.0, 22.0), _status, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		if _hint != "":
			var hint_width := font.get_string_size(_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 24.0
			draw_rect(Rect2(Vector2((size.x - hint_width) * 0.5, 148.0), Vector2(hint_width, 24.0)), INK)
			draw_string(font, Vector2(0.0, 165.0), _hint, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, DIM)
	if _marker and _result.is_empty():
		_draw_marker(font)
	if not _result.is_empty():
		_draw_results(font)


# Losango sobre o lugar do round; fora da tela, encosta na borda e vira seta.
func _draw_marker(font: Font) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var point := camera.unproject_position(_marker_at)
	var behind := camera.is_position_behind(_marker_at)
	var inside := Rect2(Vector2(EDGE, TOP), size - Vector2(EDGE * 2.0, TOP + EDGE))
	var center := inside.get_center()
	if behind:
		point = center + (center - point)
	if behind or not inside.has_point(point):
		var direction := point - center
		if direction.length() < 1.0:
			direction = Vector2.DOWN
		var reach := minf(
				(inside.size.x * 0.5) / maxf(absf(direction.x), 0.001),
				(inside.size.y * 0.5) / maxf(absf(direction.y), 0.001))
		point = center + direction * reach
		var forward := direction.normalized()
		var side := forward.orthogonal()
		draw_colored_polygon(PackedVector2Array([point + forward * 16.0,
				point - forward * 8.0 + side * 11.0, point - forward * 8.0 - side * 11.0]), _marker_color)
	else:
		draw_colored_polygon(PackedVector2Array([point + Vector2(0, -13), point + Vector2(10, 0),
				point + Vector2(0, 13), point + Vector2(-10, 0)]), _marker_color)
	var meters := camera.global_position.distance_to(_marker_at)
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player:
		meters = (player.global_position - _marker_at).slide(Vector3.UP).length()
	var text := "%s  %d m" % [_marker_label, int(meters)]
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var at := Vector2(clampf(point.x - width * 0.5, 12.0, size.x - width - 12.0), point.y + 36.0)
	draw_rect(Rect2(at - Vector2(8.0, 17.0), Vector2(width + 16.0, 24.0)), INK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)


func _draw_results(font: Font) -> void:
	var grade: int = _result.get(&"grade", 0)
	var seconds: float = _result.get(&"time", 0.0)
	var extent := Vector2(560.0, 360.0)
	# À direita, para não cobrir o herói no centro da tela.
	var origin := Vector2(size.x - extent.x - 48.0, (size.y - extent.y) * 0.5 + (1.0 - _appear) * 40.0)
	var fade := Color(1, 1, 1, _appear)
	draw_rect(Rect2(origin, extent), INK * fade)
	draw_rect(Rect2(origin, Vector2(extent.x, 6.0)), GUIDE * fade)
	draw_string(font, origin + Vector2(32.0, 52.0), "%s FORA DO AR" % _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE * fade)
	draw_string(font, origin + Vector2(32.0, 84.0), "ROUNDS VENCIDOS", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, DIM * fade)
	draw_string(font, origin + Vector2(32.0, 236.0), str(_result.get(&"round", 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 150, GUIDE * fade)
	if _result.get(&"new_record", false):
		draw_string(font, origin + Vector2(32.0, 276.0), "NOVO RECORDE", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, LIVE * fade)
	var lines: Array[PackedStringArray] = [
		["Derrotados", str(_result.get(&"defeated", 0))],
		["Tempo de luta", "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]],
		["Melhor nota", StyleRank.RANKS[grade] if grade > 0 else "-"],
		["Recorde", "%d rounds" % _result.get(&"record", 0)],
	]
	for index: int in lines.size():
		var y := 128.0 + index * 38.0
		draw_string(font, origin + Vector2(300.0, y), lines[index][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, DIM * fade)
		draw_string(font, origin + Vector2(300.0, y), lines[index][1], HORIZONTAL_ALIGNMENT_RIGHT, 228.0, 22, Color.WHITE * fade)
	draw_string(font, origin + Vector2(32.0, extent.y - 28.0), "%s  ·  nova transmissão" % _restart_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, GUIDE * fade)
