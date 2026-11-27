class_name EncounterPanel
extends Control
## Letreiro do encontro (leva atual, quantos faltam) e o quadro final com a nota de estilo.
## Só desenha: quem conta é o EncounterDirector.

const INK := Color(0.03, 0.04, 0.06, 0.88)
const LIVE := Color(1.0, 0.25, 0.3)
const DIM := Color(0.7, 0.74, 0.82)

var _status: String = ""
var _title: String = ""
var _result: Dictionary = {}
var _restart_hint: String = ""
var _appear: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func set_status(text: String) -> void:
	_status = text
	queue_redraw()


func show_results(title: String, result: Dictionary, restart_hint: String) -> void:
	_title = title
	_result = result
	_restart_hint = restart_hint
	_appear = 0.0
	queue_redraw()


func hide_results() -> void:
	_result = {}
	queue_redraw()


func _process(delta: float) -> void:
	if not _result.is_empty() and _appear < 1.0:
		_appear = minf(1.0, _appear + delta * 3.0)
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
	if _result.is_empty():
		return
	var grade: int = _result.get(&"grade", 1)
	var peak: int = _result.get(&"peak", 0)
	var seconds: float = _result.get(&"time", 0.0)
	var color := StyleRank.COLORS[grade]
	var extent := Vector2(560.0, 360.0)
	# À direita, para não cobrir o herói no centro da tela.
	var origin := Vector2(size.x - extent.x - 48.0, (size.y - extent.y) * 0.5 + (1.0 - _appear) * 40.0)
	var fade := Color(1, 1, 1, _appear)
	draw_rect(Rect2(origin, extent), INK * fade)
	draw_rect(Rect2(origin, Vector2(extent.x, 6.0)), color * fade)
	draw_string(font, origin + Vector2(32.0, 52.0), "%s ENCERRADA" % _title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE * fade)
	draw_string(font, origin + Vector2(32.0, 84.0), "NOTA DE ESTILO", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, DIM * fade)
	draw_string(font, origin + Vector2(32.0, 236.0), StyleRank.RANKS[grade], HORIZONTAL_ALIGNMENT_LEFT, -1, 150, color * fade)
	var lines: Array[PackedStringArray] = [
		["Tempo", "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]],
		["Derrotados", str(_result.get(&"defeated", 0))],
		["Melhor momento", StyleRank.RANKS[peak] if peak > 0 else "-"],
		["Dano sofrido", str(int(_result.get(&"damage", 0.0)))],
	]
	for index: int in lines.size():
		var y := 128.0 + index * 38.0
		draw_string(font, origin + Vector2(300.0, y), lines[index][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, DIM * fade)
		draw_string(font, origin + Vector2(300.0, y), lines[index][1], HORIZONTAL_ALIGNMENT_RIGHT, 228.0, 22, Color.WHITE * fade)
	draw_string(font, origin + Vector2(32.0, extent.y - 28.0), "%s  ·  nova transmissão" % _restart_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, color * fade)
