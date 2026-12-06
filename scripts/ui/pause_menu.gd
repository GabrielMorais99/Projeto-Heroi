class_name PauseMenu
extends CanvasLayer

# Menu de pausa: Esc para o jogo inteiro e abre o menu. Daqui também se liga o Modo treino,
# em que os inimigos ficam parados e não atacam (para testar golpes e poderes com calma).

var _panel: Control
var _calm_button: Button
var _effects_button: Button
var _first: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_refresh()
	_panel.hide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		set_open(not get_tree().paused)
		get_viewport().set_input_as_handled()


func set_open(open: bool) -> void:
	get_tree().paused = open
	_panel.visible = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		_refresh()
		_first.grab_focus()


func _build() -> void:
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.09, 0.72)
	_panel.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(380, 0)
	box.add_theme_constant_override(&"separation", 12)
	center.add_child(box)
	var title := Label.new()
	title.text = "PAUSADO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 44)
	title.add_theme_color_override(&"font_color", Color(0.78, 0.72, 1.0))
	box.add_child(title)
	_first = _button(box, "Continuar", func() -> void: set_open(false))
	_calm_button = _button(box, "", _toggle_calm)
	_effects_button = _button(box, "", _toggle_effects)
	_button(box, "Reiniciar", _restart)
	_button(box, "Sair do jogo", func() -> void: get_tree().quit())
	var hint := Label.new()
	hint.text = "Esc: continuar"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override(&"font_color", Color(0.7, 0.7, 0.85, 0.8))
	box.add_child(hint)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 52)
	button.add_theme_font_size_override(&"font_size", 22)
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _toggle_calm() -> void:
	EnemyGrunt.calm = not EnemyGrunt.calm
	_refresh()


func _toggle_effects() -> void:
	var atmosphere := get_tree().get_first_node_in_group(&"atmosphere") as Atmosphere
	if atmosphere:
		atmosphere.set_effects_enabled(not atmosphere.is_effects_enabled())
	_refresh()


func _refresh() -> void:
	_calm_button.text = "Modo treino: LIGADO (inimigos parados)" if EnemyGrunt.calm \
			else "Modo treino: desligado (inimigos atacam)"
	var atmosphere := get_tree().get_first_node_in_group(&"atmosphere") as Atmosphere
	_effects_button.visible = atmosphere != null
	if atmosphere:
		_effects_button.text = "Efeitos de luz: ligados" if atmosphere.is_effects_enabled() \
				else "Efeitos de luz: desligados"


func _restart() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
