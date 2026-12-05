class_name EditIcons
extends RefCounted

# Ícones vetoriais, cor de destaque, nome curto e descrição de cada Edição de Realidade,
# usados no HUD (fileira de poderes) e na roda de seleção. Tudo desenhado com primitivas:
# não depende de textura.

const ACCENTS: Dictionary[StringName, Color] = {
	&"pause": Color("#7fd7ff"),
	&"invert": Color("#c49bff"),
	&"echo": Color("#ffd35c"),
	&"teleport": Color("#5cf2c4"),
	&"blink": Color("#ff8fd1"),
	&"swap": Color("#ffa65c"),
	&"mark": Color("#8ff07a"),
	&"banish": Color("#ff6978"),
	&"point_snap": Color("#9d9aff"),
}
## Nome curto para o slot do HUD (o nome completo aparece na roda).
const SHORT_NAMES: Dictionary[StringName, String] = {
	&"pause": "Tempo",
	&"invert": "Antigrav.",
	&"echo": "Eco",
	&"teleport": "Tele Push",
	&"blink": "Teleporte",
	&"swap": "Troca",
	&"banish": "Exílio",
	&"point_snap": "Apontar",
}
const DESCRIPTIONS: Dictionary[StringName, String] = {
	&"pause": "Congela os inimigos em volta. Estale de novo e os golpes guardados estouram juntos.",
	&"invert": "Todo mundo em volta flutua por 4 s. Depois, despenca.",
	&"echo": "O próximo chute que acertar se repete sozinho.",
	&"teleport": "Teleporta quem você acabou de acertar para onde mirar: no alto, em cima de outro inimigo ou contra uma parede.",
	&"blink": "Você some e reaparece atrás do inimigo mirado.",
	&"swap": "Você e o inimigo mirado trocam de lugar.",
	&"mark": "Crava uma âncora aqui. Use de novo para voltar a ela de onde estiver.",
	&"banish": "Joga todos até 14 m para outra dimensão: viram desenho no chão ou na parede. De novo: traz de volta. Em Modo Desenho, seu chute os acorda e a luta é ali, no papel.",
	&"point_snap": "Suspende os inimigos à frente até 22 m. Os impactos ficam guardados até todos despencarem juntos.",
}


static func accent(id: StringName) -> Color:
	return ACCENTS.get(id, Color("#7fd7ff"))


static func short_name(id: StringName, label: String) -> String:
	if id == &"mark" or label.begins_with("Soltar"):
		return label.trim_suffix(" o Tempo")
	return SHORT_NAMES.get(id, label)


static func description(id: StringName) -> String:
	return DESCRIPTIONS.get(id, "")


## Desenha o ícone de `id` centrado em `center`, cabendo num círculo de raio `r`.
static func draw(canvas: CanvasItem, id: StringName, center: Vector2, r: float, color: Color, label: String = "") -> void:
	var w := maxf(2.0, r * 0.16)
	match id:
		&"pause":
			if label.begins_with("Soltar"):
				_play(canvas, center, r, color)
			else:
				canvas.draw_rect(Rect2(center + Vector2(-r * 0.55, -r * 0.7), Vector2(r * 0.38, r * 1.4)), color)
				canvas.draw_rect(Rect2(center + Vector2(r * 0.17, -r * 0.7), Vector2(r * 0.38, r * 1.4)), color)
		&"invert":
			_arrow(canvas, center + Vector2(-r * 0.35, r * 0.7), center + Vector2(-r * 0.35, -r * 0.7), r * 0.42, color, w)
			_arrow(canvas, center + Vector2(r * 0.35, -r * 0.7), center + Vector2(r * 0.35, r * 0.7), r * 0.42, color, w)
		&"echo":
			canvas.draw_circle(center + Vector2(-r * 0.45, 0.0), r * 0.22, color)
			for i in 3:
				var radius := r * (0.45 + 0.3 * i)
				canvas.draw_arc(center + Vector2(-r * 0.45, 0.0), radius, -0.85, 0.85, 12, Color(color, 1.0 - 0.25 * i), w)
		&"teleport":
			_dashed_rect(canvas, Rect2(center - Vector2(r * 0.8, r * 0.6), Vector2(r * 1.6, r * 1.2)), color, w)
			canvas.draw_line(center + Vector2(-r * 0.3, -r * 0.3), center + Vector2(r * 0.3, r * 0.3), color, w)
			canvas.draw_line(center + Vector2(r * 0.3, -r * 0.3), center + Vector2(-r * 0.3, r * 0.3), color, w)
		&"blink":
			var bolt := PackedVector2Array([
				center + Vector2(r * 0.15, -r * 0.9), center + Vector2(-r * 0.45, r * 0.1),
				center + Vector2(-r * 0.02, r * 0.1), center + Vector2(-r * 0.2, r * 0.9),
				center + Vector2(r * 0.5, -r * 0.15), center + Vector2(r * 0.05, -r * 0.15),
			])
			canvas.draw_colored_polygon(bolt, color)
		&"swap":
			_arrow(canvas, center + Vector2(-r * 0.8, -r * 0.3), center + Vector2(r * 0.8, -r * 0.3), r * 0.38, color, w)
			_arrow(canvas, center + Vector2(r * 0.8, r * 0.35), center + Vector2(-r * 0.8, r * 0.35), r * 0.38, color, w)
		&"mark":
			if label == "Retorno":
				canvas.draw_arc(center + Vector2(0.0, r * 0.05), r * 0.55, PI, TAU * 0.98, 16, color, w)
				canvas.draw_line(center + Vector2(r * 0.55, r * 0.05), center + Vector2(r * 0.55, r * 0.75), color, w)
				_arrow(canvas, center + Vector2(-r * 0.55, r * 0.0), center + Vector2(-r * 0.55, r * 0.8), r * 0.38, color, w)
			else:
				canvas.draw_arc(center, r * 0.75, 0.0, TAU, 28, color, w)
				canvas.draw_arc(center, r * 0.4, 0.0, TAU, 20, color, w)
				canvas.draw_circle(center, r * 0.14, color)
		&"banish":
			# Duas metades de um quadro afastadas por uma fenda: a brecha entre dimensões.
			canvas.draw_rect(Rect2(center + Vector2(-r * 0.85, -r * 0.7), Vector2(r * 0.62, r * 1.4)), color)
			canvas.draw_rect(Rect2(center + Vector2(r * 0.23, -r * 0.7), Vector2(r * 0.62, r * 1.4)), color)
			var crack := PackedVector2Array([
				center + Vector2(0.0, -r * 0.9), center + Vector2(-r * 0.12, -r * 0.35), center + Vector2(r * 0.1, 0.0),
				center + Vector2(-r * 0.1, r * 0.4), center + Vector2(0.0, r * 0.9),
			])
			canvas.draw_polyline(crack, color, w * 0.6)
		&"point_snap":
			var origin := center + Vector2.LEFT * r * 0.5
			canvas.draw_arc(origin, r * 0.36, -1.0, 1.0, 12, color, w, true)
			canvas.draw_arc(origin, r * 0.65, -1.0, 1.0, 16, color, w, true)
			_arrow(canvas, origin, center + Vector2.RIGHT * r * 0.9, r * 0.4, color, w)
		_:
			canvas.draw_circle(center, r * 0.5, color)


static func _arrow(canvas: CanvasItem, from: Vector2, to: Vector2, head: float, color: Color, width: float) -> void:
	var direction := (to - from).normalized()
	var side := Vector2(-direction.y, direction.x)
	canvas.draw_line(from, to - direction * head * 0.6, color, width)
	canvas.draw_colored_polygon(PackedVector2Array([
		to, to - direction * head + side * head * 0.6, to - direction * head - side * head * 0.6,
	]), color)


static func _play(canvas: CanvasItem, center: Vector2, r: float, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-r * 0.45, -r * 0.7), center + Vector2(r * 0.7, 0.0), center + Vector2(-r * 0.45, r * 0.7),
	]), color)


static func _dashed_rect(canvas: CanvasItem, rect: Rect2, color: Color, width: float) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		canvas.draw_dashed_line(corners[i], corners[(i + 1) % 4], color, width, width * 2.2)
