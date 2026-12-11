class_name ControlsPanel
extends CanvasLayer
## Painel lateral com os comandos e os combos. TAB mostra ou esconde.

const BACKGROUND := Color(0.06, 0.07, 0.1, 0.93)
const ACCENT := Color(0.35, 0.92, 1.0)
const MUTED := Color(0.62, 0.66, 0.74)

## Seções do painel: título e linhas [tecla, o que faz].
@export var sections: Array[Dictionary] = [
	{"title": "MOVER", "lines": [
		["W A S D", "andar"],
		["Espaço", "pular; de novo no ar: cambalhota"],
		["Shift", "dash (com o direcional, sai correndo)"],
		["Mouse", "câmera"],
	]},
	{"title": "LUTAR", "lines": [
		["J / clique esq.", "chute rápido"],
		["K / clique dir.", "chute pesado"],
		["Segurar J", "combo automático"],
	]},
	{"title": "COMBOS", "lines": [
		["J  J  J", "lateral, frontal, giratório"],
		["J  K", "chute alto"],
		["J  J  K", "giratório para trás"],
		["espada: J  J  J", "três cortes"],
		["espada: K", "corte forte"],
		["espada + V: K", "Corte de Dimensão"],
		["no ar: J  J  K", "joelhada, chute, mergulho"],
	]},
	{"title": "PODERES", "lines": [
		["Q (toque)", "vira desenho: câmera 3D, intocável"],
		["Q (segurar)", "câmera lenta: escolha a dimensão"],
		["1  2  3  4", "atalhos: lançam o poder na hora, até no combo"],
		["E (toque)", "estalo: lança o poder escolhido na roda"],
		["E (segurar)", "roda dos 8 poderes; 1–4 põe no atalho"],
		["Tele Push", "mire; E, J ou clique esq. confirma, Q cancela"],
		["C", "combo pronto: teleporta, lança, troca 2D/3D"],
		["Desenho + parede", "entra na parede; Espaço sai"],
		["G", "pegar objeto; G de novo: lança um ataque"],
		["B", "objeto vira espada (30 s)"],
		["V", "transformação: estalo e cabelo branco"],
		["T", "provocar"],
		["Segurar Ctrl", "Presciência: desvia sozinho dos golpes"],
		["Esc", "pausa (menu e modo treino)"],
	]},
]
@export var toggle_key: Key = KEY_TAB
@export var start_open: bool = true

var _box: PanelContainer
var _hint: Label
var _edit_menu: RadialMenu
var _toast: Label
var _toast_tween: Tween
var _banner: Label
var _banner_tween: Tween

## Letreiros de "sistema" que cobrem a tela nos poderes fortes.
const BANNERS: Dictionary[StringName, String] = {
	&"transmute_sword": "CONVERTER: LÂMINA",
	&"dimension_cut": "CORTAR: DIMENSÃO",
	&"point_snap": "SUSPENDER",
	&"banish": "EXÍLIO: OUTRA DIMENSÃO", &"teleport": "TELE PUSH",
	&"combo": "EXECUTANDO…", &"transform": "PERMISSÃO: TOTAL",
	&"transmute_burst": "ARQUIVO CORROMPIDO", &"transmute_shrink": "REDIMENSIONAR 28%",
	&"transmute_beam": "ENVIAR →", &"transmute_blade": "CORTAR", &"resume": "CONTINUAR", &"pause": "PAUSADO",
}

const SNAP_NAMES: Dictionary[StringName, String] = {
	&"transmute_sword": "ESPADA", &"sword_break": "ESPADA DESFEITA",
	&"dimension_cut": "CORTE DE DIMENSÃO",
	&"point_snap": "ESTALO APONTADO",
	&"paper": "DESENHO", &"pause": "PARAR O TEMPO", &"resume": "TEMPO SOLTO", &"echo": "GOLPE ECO", &"invert": "ANTIGRAVIDADE",
	&"banish": "EXÍLIO", &"teleport": "TELE PUSH",
	&"blink": "TELEPORTE", &"swap": "TROCA DE LUGAR", &"mark": "ÂNCORA",
	&"combo": "COMBO DE REALIDADE", &"transform": "TRANSFORMAÇÃO", &"revert": "FORMA NORMAL", &"pick": "PEGOU", &"transmute_beam": "FEIXE", &"transmute_blade": "LÂMINA", &"transmute_burst": "EXPLOSÃO", &"transmute_shrink": "BONEQUINHOS",
}


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hint = _label("TAB  comandos", 14, MUTED)
	_hint.position = Vector2(28.0, 120.0)
	add_child(_hint)
	_box = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = BACKGROUND
	style.border_color = ACCENT
	style.border_width_left = 3
	style.set_content_margin_all(12.0)
	_box.add_theme_stylebox_override(&"panel", style)
	_box.position = Vector2(28.0, 120.0)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 3)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(column)
	for section: Dictionary in sections:
		column.add_child(_label(str(section["title"]), 14, ACCENT))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override(&"h_separation", 14)
		grid.add_theme_constant_override(&"v_separation", 1)
		grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(grid)
		for line: Array in section["lines"]:
			grid.add_child(_label(str(line[0]), 14, Color.WHITE))
			grid.add_child(_label(str(line[1]), 14, MUTED))
	column.add_child(_label("TAB  esconder", 12, MUTED))
	_set_open(start_open)
	_edit_menu = RadialMenu.new()
	add_child(_edit_menu)
	var player := get_parent() as PlayerController
	if player:
		player.edit_selector.connect(_on_edit_selector.bind(player))
		player.reality_snap.connect(_on_reality_snap)
		var rank_display := StyleRank.new()
		add_child(rank_display)
		rank_display.watch(player)
	_toast = _label("", 34, ACCENT)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.position.y = 150.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.modulate.a = 0.0
	add_child(_toast)


func _show_banner(text: String) -> void:
	if not _banner:
		_banner = _label("", 110, Color(1, 1, 1, 0.16))
		_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(_banner)
		move_child(_banner, 0)
	_banner.text = text
	_banner.modulate.a = 1.0
	_banner.scale = Vector2.ONE
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween().set_ignore_time_scale(true)
	_banner_tween.tween_interval(0.35)
	_banner_tween.tween_property(_banner, ^"modulate:a", 0.0, 0.45)


## Nome do efeito do estalo, no alto da tela, por um instante.
func _on_reality_snap(kind: StringName) -> void:
	if BANNERS.has(kind):
		_show_banner(BANNERS[kind])
	_toast.text = SNAP_NAMES.get(kind, String(kind).to_upper())
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween().set_ignore_time_scale(true)
	_toast_tween.tween_interval(0.5)
	_toast_tween.tween_property(_toast, ^"modulate:a", 0.0, 0.4)


func _on_edit_selector(open: bool, choice: int, player: PlayerController) -> void:
	if not open:
		_edit_menu.hide()
		return
	var names := PackedStringArray()
	var ids: Array[StringName] = []
	var quick := PackedInt32Array()
	for i in player.edits.slots.size():
		var edit := player.edits.slots[i]
		names.append("Soltar o Tempo" if edit.id == &"pause" and player.is_time_stopped() else edit.display_label(player))
		ids.append(edit.id)
		quick.append(player.edits.quick_of(i))
	_edit_menu.open(names, choice, ids, quick)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _set_open(open: bool) -> void:
	_box.visible = open
	_hint.visible = not open


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.physical_keycode == toggle_key:
		_set_open(not _box.visible)
		get_viewport().set_input_as_handled()
