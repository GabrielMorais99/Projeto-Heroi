class_name RadialMenu
extends Control
## Menu em roda no centro da tela (seletor de Edições). Só desenha: quem escolhe é o jogador.

const BACKGROUND := Color(0.03, 0.04, 0.06, 0.6)
const PANEL := Color(0.06, 0.07, 0.1, 0.92)
const MUTED := Color(0.62, 0.66, 0.74)

@export var title: String = "EDIÇÃO"
@export var accent: Color = Color(0.35, 0.92, 1.0)

var labels: PackedStringArray = []
var choice: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func open(new_labels: PackedStringArray, new_choice: int) -> void:
	labels = new_labels
	choice = new_choice
	show()
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var center := size * 0.5
	var count := labels.size()
	draw_circle(center, 270.0, BACKGROUND)
	for i in count:
		var angle := TAU * i / maxi(count, 1)
		var slot_center := center + Vector2(sin(angle), -cos(angle)) * 195.0
		var chosen := i == choice
		var extent := Vector2(210.0, 60.0) if chosen else Vector2(180.0, 50.0)
		var corner := slot_center - extent * 0.5
		draw_rect(Rect2(corner, extent), PANEL)
		draw_rect(Rect2(corner, Vector2(4.0, extent.y)), accent if chosen else MUTED)
		draw_string(font, slot_center - Vector2(extent.x * 0.5, -9.0), "%d  %s" % [i + 1, labels[i]],
				HORIZONTAL_ALIGNMENT_CENTER, extent.x, 26 if chosen else 21, Color.WHITE if chosen else MUTED)
	draw_string(font, center + Vector2(-150.0, 8.0), title, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 30, Color.WHITE)
