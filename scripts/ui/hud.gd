extends Control

const INK := Color(0.055, 0.069, 0.10, 0.96)
const WHITE := Color("#f7f4ef")
const MUTED := Color("#abb8cf")
const TRACK := Color("#354054")
const RED := Color("#ff6978")
const TIER_COLORS: Array[Color] = [
	Color("#abb8cf"), Color("#69dbd5"), Color("#a9ee82"),
	Color("#ffd878"), Color("#fff0ae"),
]
const REASON_LABELS: Dictionary[StringName, String] = {
	&"variety": "Variedade",
	&"repeat": "Repetição",
	&"combo": "Combo",
	&"dimension_cancel": "Dimension Cancel",
	&"style": "Troca de estilo",
	&"defeat": "Inimigo derrotado",
	&"air_defeat": "Derrota aérea",
	&"damage": "Dano recebido",
	&"idle": "Inatividade",
	&"idle_shift": "Estalo",
	&"prescience": "Presciência",
	&"perfect_dodge": "Desvio perfeito",
	&"edit": "Edição",
	&"edit_combo": "Edição em combo",
}
const MARGIN: float = 28.0
const ARC_START: float = -PI * 0.5
const ARC_GAP: float = 0.10

@onready var _font: Font = get_theme_default_font()

var _health: float
var _max_health: float = 1.0
var _combo: int
var _style: String
var _reason: String
var _loss: bool
var _effect: float
var _trust_tween: Tween
var _style_tween: Tween
var _alert: String
var _edits: EditCaster
var _selector_open: bool = false
var _selector_choice: int = 0
var _alert_tween: Tween


func _ready() -> void:
	add_to_group(&"hud")
	var player := get_tree().get_first_node_in_group(&"player") as PlayerController
	if player:
		_on_health_changed(player.health.current, player.health.max_health)
		_on_combo_changed(player.combo_count)
		player.health.changed.connect(_on_health_changed)
		player.combo_changed.connect(_on_combo_changed)
		_edits = player.edits
		player.dimension_selector.connect(_on_dimension_selector)
		_edits.edit_failed.connect(func(_edit: RealityEdit, reason: String) -> void: show_alert(reason))
	Trust.trust_changed.connect(_on_trust_changed)
	Dimension.style_changed.connect(_on_style_changed)
	resized.connect(queue_redraw)


func _on_health_changed(current: float, max_health: float) -> void:
	_health = current
	_max_health = max_health
	queue_redraw()


func _on_combo_changed(count: int) -> void:
	_combo = count
	queue_redraw()


func _on_trust_changed(_value: float, delta: float, reason: StringName) -> void:
	_loss = delta < 0.0
	var amount := ("−" if _loss else "+") + String.num(absf(delta), 2)
	_reason = "%s %s" % [REASON_LABELS.get(reason, String(reason)), amount]
	if _trust_tween:
		_trust_tween.kill()
	_set_effect(1.0)
	_trust_tween = create_tween().set_ignore_time_scale(true)
	_trust_tween.tween_method(_set_effect, 1.0, 0.0, 0.25)
	_trust_tween.tween_interval(0.75)
	_trust_tween.tween_callback(_hide_reason)


func _set_effect(progress: float) -> void:
	_effect = progress
	queue_redraw()


func _hide_reason() -> void:
	_reason = ""
	queue_redraw()


func _on_style_changed(style: RealityStyle) -> void:
	_style = style.display_name if style else "Real"
	if _style_tween:
		_style_tween.kill()
	_style_tween = create_tween().set_ignore_time_scale(true)
	_style_tween.tween_interval(1.2)
	_style_tween.tween_callback(_hide_style)
	queue_redraw()


func _on_dimension_selector(open: bool, choice: int) -> void:
	_selector_open = open
	_selector_choice = choice
	queue_redraw()


func _draw_selector() -> void:
	var center := size * 0.5
	var count := Dimension.layer_count()
	draw_circle(center, 270.0, Color(0.03, 0.04, 0.06, 0.6))
	for i in count:
		var angle := TAU * i / count
		var slot_center := center + Vector2(sin(angle), -cos(angle)) * 195.0
		var chosen := i == _selector_choice
		var extent := Vector2(210.0, 60.0) if chosen else Vector2(180.0, 50.0)
		var accent := Color(0.95, 0.2, 0.85) if chosen else MUTED
		_draw_panel(slot_center - extent * 0.5, extent, accent)
		var label := "%d  %s" % [i + 1, Dimension.layer_name(i)]
		if i == Dimension.layer:
			label += "  •"
		draw_string(_font, slot_center - Vector2(extent.x * 0.5, -9.0), label,
				HORIZONTAL_ALIGNMENT_CENTER, extent.x, 26 if chosen else 21, WHITE if chosen else MUTED)
	draw_string(_font, center + Vector2(-150.0, 8.0), "ESTALO", HORIZONTAL_ALIGNMENT_CENTER, 300.0, 30, WHITE)


func show_alert(text: String) -> void:
	_alert = text
	if _alert_tween:
		_alert_tween.kill()
	_alert_tween = create_tween().set_ignore_time_scale(true)
	_alert_tween.tween_interval(1.4)
	_alert_tween.tween_callback(_hide_alert)
	queue_redraw()


func _hide_alert() -> void:
	_alert = ""
	queue_redraw()


func _hide_style() -> void:
	_style = ""
	queue_redraw()


func _draw() -> void:
	_draw_health(Vector2(MARGIN, MARGIN))
	_draw_trust(Vector2(MARGIN, size.y - MARGIN - 146.0))
	_draw_combat(Vector2(size.x - MARGIN - 236.0, size.y * 0.45))
	_draw_edits(Vector2(size.x - MARGIN - 3.0 * 118.0, size.y - MARGIN - 64.0))
	if _selector_open:
		_draw_selector()
	if not _alert.is_empty():
		var alert_origin := Vector2(size.x * 0.5 - 220.0, MARGIN + 40.0)
		_draw_panel(alert_origin, Vector2(440.0, 56.0), Color(0.95, 0.2, 0.85))
		draw_string(_font, alert_origin + Vector2(0.0, 38.0), _alert, HORIZONTAL_ALIGNMENT_CENTER,
				440.0, 26, WHITE)


func _draw_health(origin: Vector2) -> void:
	_draw_panel(origin, Vector2(270.0, 68.0), RED)
	draw_string(_font, origin + Vector2(16.0, 27.0), "VIDA", HORIZONTAL_ALIGNMENT_LEFT,
			-1, 18, WHITE)
	var health_text := "%d / %d" % [ceili(_health), ceili(_max_health)]
	draw_string(_font, origin + Vector2(94.0, 27.0), health_text,
			HORIZONTAL_ALIGNMENT_RIGHT, 160, 18, WHITE)
	var bar := Rect2(origin + Vector2(16.0, 40.0), Vector2(238.0, 12.0))
	draw_rect(bar, TRACK)
	bar.size.x *= clampf(_health / maxf(_max_health, 1.0), 0.0, 1.0)
	draw_rect(bar, RED)


func _draw_trust(origin: Vector2) -> void:
	var tier := Trust.get_tier()
	var accent := TIER_COLORS[tier]
	var shake := sin(_effect * TAU * 2.0) * _effect * 9.0 if _loss else 0.0
	origin.x += shake
	var feedback_color := accent.lerp(RED, _effect) if _loss else accent
	_draw_panel(origin, Vector2(344.0, 146.0), feedback_color)
	var center := origin + Vector2(70.0, 73.0)
	draw_string(_font, origin + Vector2(136.0, 49.0), "CONFIANÇA", HORIZONTAL_ALIGNMENT_LEFT,
			-1, 22, WHITE)
	if tier == TIER_COLORS.size() - 1:
		draw_string(_font, origin + Vector2(136.0, 80.0), "MANIFESTAÇÃO",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 20, accent)
	if not _reason.is_empty():
		draw_string(_font, origin + Vector2(136.0, 116.0), _reason,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 16, RED if _loss else accent)
	_draw_trust_ring(center, feedback_color, tier)


func _draw_trust_ring(center: Vector2, accent: Color, tier: int) -> void:
	var radius := 48.0
	if not _loss:
		radius *= 1.0 + sin(_effect * PI) * 0.16
	var thresholds := Trust.rules.tier_thresholds
	var segment_count := thresholds.size() - 1
	var angle_per_segment := TAU / segment_count
	for index: int in range(segment_count):
		var start := ARC_START + index * angle_per_segment + ARC_GAP
		var end := start + angle_per_segment - ARC_GAP * 2.0
		var fill := inverse_lerp(thresholds[index], thresholds[index + 1], Trust.value)
		if tier == segment_count:
			draw_arc(center, radius, start, end, 20, Color(accent, 0.22), 19.0, true)
		draw_arc(center, radius, start, end, 20, TRACK, 8.0, true)
		if fill > 0.0:
			draw_arc(center, radius, start, lerpf(start, end, minf(fill, 1.0)),
					20, accent, 8.0, true)
	var display_value := mini(roundi(Trust.value), 99) if Trust.value < 100.0 else 100
	draw_string(_font, center + Vector2(-38.0, 12.0), str(display_value),
			HORIZONTAL_ALIGNMENT_CENTER, 76, 34, WHITE)


func _draw_combat(origin: Vector2) -> void:
	if _combo > 0:
		_draw_panel(origin, Vector2(236.0, 89.0), WHITE)
		draw_string(_font, origin + Vector2(16.0, 31.0), "COMBO", HORIZONTAL_ALIGNMENT_LEFT,
				-1, 18, MUTED)
		draw_string(_font, origin + Vector2(16.0, 70.0), str(_combo), HORIZONTAL_ALIGNMENT_RIGHT,
				200, 58, WHITE)
	if not _style.is_empty():
		var style_origin := origin + Vector2(0.0, 98.0)
		_draw_panel(style_origin, Vector2(236.0, 44.0), MUTED)
		draw_string(_font, style_origin + Vector2(16.0, 29.0), _style,
				HORIZONTAL_ALIGNMENT_RIGHT, 200, 21, WHITE)


func _process(_delta: float) -> void:
	if _edits:
		queue_redraw()


func _draw_edits(origin: Vector2) -> void:
	if not _edits:
		return
	for i in _edits.slots.size():
		var edit := _edits.slots[i]
		var slot_origin := origin + Vector2(i * 118.0, 0.0)
		var unlocked := _edits.is_unlocked(edit)
		var accent := WHITE if i == _edits.selected else MUTED
		_draw_panel(slot_origin, Vector2(110.0, 64.0), accent)
		var text_color := WHITE if unlocked else MUTED
		draw_string(_font, slot_origin + Vector2(0.0, 28.0), edit.display_name,
				HORIZONTAL_ALIGNMENT_CENTER, 110.0, 19 if i == _edits.selected else 16, text_color)
		draw_string(_font, slot_origin + Vector2(0.0, 48.0), "%d" % int(edit.trust_cost),
				HORIZONTAL_ALIGNMENT_CENTER, 110.0, 13, MUTED)
		var ratio := _edits.cooldown_ratio(edit)
		if ratio > 0.0:
			draw_rect(Rect2(slot_origin + Vector2(8.0, 56.0), Vector2(94.0 * ratio, 4.0)), MUTED)


func _draw_panel(origin: Vector2, extent: Vector2, accent: Color) -> void:
	var corners := PackedVector2Array([
		origin, origin + Vector2(extent.x, 0.0), origin + Vector2(extent.x, extent.y - 12.0),
		origin + Vector2(extent.x - 12.0, extent.y), origin + Vector2(0.0, extent.y),
	])
	draw_colored_polygon(corners, INK)
	draw_rect(Rect2(origin, Vector2(4.0, extent.y)), accent)
