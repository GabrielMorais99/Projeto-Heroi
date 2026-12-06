extends SceneTree

const CONFIG_PATH := "user://atmosphere_test.cfg"
const NIGHT: Resource = preload("res://data/world/night_atmosphere.tres")

var _failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _clear_config() -> void:
	if FileAccess.file_exists(CONFIG_PATH):
		_check(DirAccess.remove_absolute(CONFIG_PATH) == OK, "arquivo de teste removido")


func _add_atmosphere(arena: Node3D) -> WorldEnvironment:
	var atmosphere := WorldEnvironment.new()
	atmosphere.set_script(load("res://scripts/world/atmosphere.gd"))
	atmosphere.settings = NIGHT
	atmosphere.settings_path = CONFIG_PATH
	arena.add_child(atmosphere)
	return atmosphere


func _run() -> void:
	_clear_config()
	var arena := Node3D.new()
	root.add_child(arena)
	current_scene = arena
	var dimension := root.get_node("Dimension")
	dimension.force_layer(0)
	var atmosphere := _add_atmosphere(arena)
	_check_environment(atmosphere.environment)
	_check_modes(atmosphere, dimension)
	_check_effects(atmosphere)
	atmosphere.free()

	# Outra instância lê a preferência gravada pela anterior.
	atmosphere = _add_atmosphere(arena)
	_check(not atmosphere.is_effects_enabled() and _effects_are_off(atmosphere),
			"a nova atmosfera já começa com os efeitos desligados")
	atmosphere.set_effects_enabled(true)
	_check(atmosphere.environment.glow_enabled and atmosphere.environment.fog_enabled
			and atmosphere.environment.volumetric_fog_enabled and _film(atmosphere).visible,
			"religar restaura brilho, névoas e filme no Real")
	_check_menu(arena, atmosphere)
	_check_uniform("toon", "glow_energy", 2.2)
	_check_uniform("toon", "floor_glow_energy", 1.0)
	_check_uniform("building", "lit_energy", 1.5)
	_check_uniform("screen", "energy", 2.2)
	_clear_config()
	quit(1 if _failed else 0)


func _check_environment(env: Environment) -> void:
	var material: ShaderMaterial = env.sky.sky_material as ShaderMaterial if env.sky else null
	_check(env.background_mode == Environment.BG_SKY and material != null
			and material.shader.resource_path == "res://shaders/night_sky.gdshader",
			"o fundo usa o shader do céu noturno")
	_check(env.tonemap_mode == NIGHT.tonemap_mode
			and is_equal_approx(env.tonemap_exposure, NIGHT.tonemap_exposure)
			and is_equal_approx(env.tonemap_agx_white, NIGHT.tonemap_white),
			"o tonemap usa modo, exposição e branco da noite")
	_check(env.glow_enabled and is_equal_approx(env.glow_hdr_threshold, 1.0)
			and is_zero_approx(env.glow_bloom), "o brilho tem corte HDR em 1,0 e bloom zero")
	_check(env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH
			and env.volumetric_fog_enabled, "as névoas de profundidade e volumétrica estão ligadas")


func _film(atmosphere: WorldEnvironment) -> CanvasLayer:
	return atmosphere.get_node_or_null("FilmFinish") as CanvasLayer


func _check_modes(atmosphere: WorldEnvironment, dimension: Node) -> void:
	var film := _film(atmosphere)
	_check(film != null and film.layer == 4, "a camada de filme fica na layer 4")
	if film == null or film.get_child_count() < 2:
		_check(false, "a camada tem a cópia e o retângulo de filme")
		return
	var copy := film.get_child(0) as BackBufferCopy
	var rect := film.get_child(1) as ColorRect
	_check(copy != null and copy.copy_mode == BackBufferCopy.COPY_MODE_VIEWPORT,
			"a cópia da tela inteira vem antes do retângulo")
	var material: ShaderMaterial = rect.material as ShaderMaterial if rect else null
	_check(material != null and material.shader.resource_path == "res://shaders/film_finish.gdshader"
			and rect.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"o retângulo usa o shader de filme e ignora o mouse")
	var env := atmosphere.environment
	dimension.force_layer(1)
	_check(not env.fog_enabled and not env.volumetric_fog_enabled, "as duas névoas desligam no 2D")
	_check(env.glow_enabled and is_equal_approx(env.glow_intensity, NIGHT.glow_intensity * NIGHT.glow_2d_scale)
			and film.visible and material != null
			and is_equal_approx(material.get_shader_parameter(&"grain"), NIGHT.grain * NIGHT.grain_2d_scale),
			"o brilho e o grão usam as escalas do 2D")
	_check(env.background_mode == Environment.BG_COLOR and env.background_color.is_equal_approx(NIGHT.background_2d_color),
			"no 2D o fundo vira a cor chapada, sem a faixa do horizonte")
	dimension.force_layer(0)
	_check(env.fog_enabled and env.volumetric_fog_enabled and env.glow_enabled
			and is_equal_approx(env.glow_intensity, NIGHT.glow_intensity) and film.visible and material != null
			and is_equal_approx(material.get_shader_parameter(&"grain"), NIGHT.grain),
			"voltar ao Real restaura as névoas, o brilho e o grão")
	_check(env.background_mode == Environment.BG_SKY, "voltar ao Real devolve o céu")


func _effects_are_off(atmosphere: WorldEnvironment) -> bool:
	var env := atmosphere.environment
	var film := _film(atmosphere)
	return (not env.glow_enabled and not env.fog_enabled and not env.volumetric_fog_enabled
			and film != null and not film.visible)


func _check_effects(atmosphere: WorldEnvironment) -> void:
	var env := atmosphere.environment
	var sky := env.sky
	atmosphere.set_effects_enabled(false)
	_check(_effects_are_off(atmosphere), "desligar desativa brilho, névoas e filme")
	_check(env.background_mode == Environment.BG_SKY and env.sky == sky and env.tonemap_mode == NIGHT.tonemap_mode,
			"o céu e o tonemap continuam ativos")
	var config := ConfigFile.new()
	_check(config.load(CONFIG_PATH) == OK and config.get_value("video", "effects", true) == false,
			"a preferência desligada foi salva no arquivo de teste")


func _check_menu(arena: Node3D, atmosphere: WorldEnvironment) -> void:
	var menu := CanvasLayer.new()
	menu.set_script(load("res://scripts/ui/pause_menu.gd"))
	arena.add_child(menu)
	menu.set_open(true)
	var effects_button: Button
	for node: Node in menu.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text.begins_with("Modo treino:"):
			effects_button = button.get_parent().get_child(button.get_index() + 1) as Button
			break
	_check(effects_button != null and effects_button.is_visible_in_tree()
			and effects_button.text == "Efeitos de luz: ligados",
			"o botão de efeitos aparece logo abaixo do Modo treino")
	if effects_button:
		effects_button.pressed.emit()
		_check(effects_button.text == "Efeitos de luz: desligados" and _effects_are_off(atmosphere),
				"pressionar o botão atualiza o texto e desliga os efeitos")
		effects_button.pressed.emit()
		_check(effects_button.text == "Efeitos de luz: ligados" and atmosphere.environment.glow_enabled,
				"pressionar de novo religa os efeitos")
	menu.set_open(false)
	atmosphere.free()
	menu.set_open(true)
	_check(effects_button != null and not effects_button.is_visible_in_tree(),
			"sem atmosfera na cena, o botão fica oculto")
	menu.set_open(false)


func _check_uniform(shader_name: String, uniform_name: String, expected: float) -> void:
	# O renderizador dummy do modo headless pode não fornecer o padrão do uniform.
	var shader := load("res://shaders/%s.gdshader" % shader_name) as Shader
	var declaration := RegEx.new()
	declaration.compile("uniform\\s+float\\s+%s\\s*=\\s*([0-9.]+)\\s*;" % uniform_name)
	var value := declaration.search(shader.code)
	_check(value != null and is_equal_approx(value.get_string(1).to_float(), expected),
			"o shader %s usa %s = %.1f" % [shader_name, uniform_name, expected])
