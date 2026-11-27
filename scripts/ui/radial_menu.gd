class_name RadialMenu
extends Control
## Menu em roda no centro da tela (seletor de Edições). Só desenha: quem escolhe é o jogador.
## Cada poder aparece com ícone e nome; o apontado cresce, ganha a cor dele e mostra a
## descrição no centro. O selo 1–4 indica em qual atalho o poder está.

const BACKGROUND := Color(0.03, 0.04, 0.06, 0.62)
const PANEL := Color(0.06, 0.07, 0.1, 0.94)
const MUTED := Color(0.62, 0.66, 0.74)
const INK := Color(0.05, 0.06, 0.09)

@export var title: String = "EDIÇÃO"
@export var accent: Color = Color(0.35, 0.92, 1.0)

var labels: PackedStringArray = []
var ids: Array[StringName] = []
## Atalho (0–3) de cada poder, ou -1.
var quick: PackedInt32Array = []
var choice: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func open(new_labels: PackedStringArray, new_choice: int, new_ids: Array[StringName] = [],
		new_quick: PackedInt32Array = PackedInt32Array()) -> void:
	labels = new_labels
	ids = new_ids
	quick = new_quick
	choice = new_choice
	show()
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var center := size * 0.5
	var count := labels.size()
	draw_circle(center, 300.0, BACKGROUND)
	draw_arc(center, 300.0, 0.0, TAU, 64, Color(1, 1, 1, 0.08), 2.0)
	for i in count:
		var angle := TAU * i / maxi(count, 1)
		var slot_center := center + Vector2(sin(angle), -cos(angle)) * 210.0
		var chosen := i == choice
		var id: StringName = ids[i] if i < ids.size() else &""
		var color := EditIcons.accent(id) if not id.is_empty() else accent
		var radius := 54.0 if chosen else 44.0
		draw_circle(slot_center, radius, PANEL)
		draw_arc(slot_center, radius, 0.0, TAU, 40, color if chosen else Color(MUTED, 0.5), 4.0 if chosen else 2.0)
		if not id.is_empty():
			EditIcons.draw(self, id, slot_center + Vector2(0.0, -8.0), 18.0 if chosen else 15.0,
					color if chosen else MUTED, labels[i])
		var name := EditIcons.short_name(id, labels[i]) if not id.is_empty() else labels[i]
		draw_string(font, slot_center + Vector2(-radius, radius * 0.55), name, HORIZONTAL_ALIGNMENT_CENTER,
				radius * 2.0, 18 if chosen else 15, Color.WHITE if chosen else MUTED)
		if i < quick.size() and quick[i] >= 0:
			var badge := slot_center + Vector2(radius * 0.62, -radius * 0.78)
			draw_circle(badge, 13.0, color)
			draw_string(font, badge + Vector2(-13.0, 6.0), str(quick[i] + 1), HORIZONTAL_ALIGNMENT_CENTER, 26.0, 16, INK)
	# Centro: nome e descrição do poder apontado.
	var chosen_id: StringName = ids[choice] if choice < ids.size() else &""
	var chosen_label := labels[choice] if choice < count else title
	draw_string(font, center + Vector2(-140.0, -34.0), chosen_label.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 280.0, 26,
			EditIcons.accent(chosen_id) if not chosen_id.is_empty() else Color.WHITE)
	var text := EditIcons.description(chosen_id)
	if not text.is_empty():
		draw_multiline_string(font, center + Vector2(-120.0, -6.0), text, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 15, 4,
				Color(1, 1, 1, 0.85))
	draw_string(font, center + Vector2(-140.0, 92.0), "1–4: pôr no atalho", HORIZONTAL_ALIGNMENT_CENTER, 280.0, 14, MUTED)
