extends SceneTree

const MANGA: RealityStyle = preload("res://data/world/styles/manga.tres")
const MANGA_SHADER: Shader = preload("res://shaders/styles/manga.gdshader")
const DEFAULT_STYLE_SET: StyleSet = preload("res://data/world/default_style_set.tres")

enum Tone { INK, DOTS, HATCH, PAPER }

var _failed: bool = false


func _initialize() -> void:
	create_timer(60.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	_check(false, "o teste da camada Mangá excedeu 60 s")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _run() -> void:
	_check_uniforms(MANGA)
	_check(MANGA in DEFAULT_STYLE_SET.styles_2d, "o conjunto padrão inclui o estilo Mangá")
	if DEFAULT_STYLE_SET.style_3d != null:
		_check_uniforms(DEFAULT_STYLE_SET.style_3d)
	for style: RealityStyle in DEFAULT_STYLE_SET.styles_2d:
		_check_uniforms(style)

	_check(MANGA.shader == MANGA_SHADER, "o estilo Mangá aponta para o shader esperado")
	for token: String in ["filter_linear_mipmap", "textureLod", "SCREEN_PIXEL_SIZE"]:
		_check(MANGA_SHADER.code.contains(token), "o shader Mangá usa %s" % token)
	_check(MANGA_SHADER.code.count("adapt_lod") >= 2,
			"o shader Mangá declara e usa adapt_lod")

	var parameters: Dictionary[StringName, Variant] = MANGA.parameters
	var shadow_limit: float = parameters.get(&"shadow_limit", 0.0)
	var dots_limit: float = parameters.get(&"dots_limit", 0.0)
	var paper_limit: float = parameters.get(&"paper_limit", 0.0)
	_check(0.0 < shadow_limit and shadow_limit < dots_limit
			and dots_limit < paper_limit and paper_limit < 1.0,
			"os limites de tom estão em ordem entre zero e um")
	_check(parameters.get(&"adapt_min_gain", INF) <= 1.0
			and parameters.get(&"adapt_max_gain", -INF) >= 1.0,
			"a faixa de ganho inclui o ganho neutro")

	_check_sample(0.03, Tone.INK, "cabelo e sombra em tinta")
	_check_sample(0.09, Tone.DOTS, "chão em retícula")
	_check_sample(0.17, Tone.HATCH, "parede em hachura")
	_check_sample(0.40, Tone.PAPER, "letreiro em papel")
	_check_layer_material()
	quit(1 if _failed else 0)


func _check_uniforms(style: RealityStyle) -> void:
	if style == null:
		_check(false, "o conjunto padrão contém uma referência vazia de estilo")
		return
	var names: Array[StringName] = []
	if style.shader != null:
		for uniform: Dictionary in style.shader.get_shader_uniform_list():
			names.append(StringName(uniform["name"]))
	for key: StringName in style.parameters:
		_check(key in names, "o shader de %s declara %s" % [style.display_name, key])


func _check_sample(night_luminance: float, expected: Tone, label: String) -> void:
	_check(_classify_tone(night_luminance, 0.20) == expected, "noite medida: " + label)
	_check(_classify_tone(night_luminance * 2.5, 0.50) == expected, "dia hipotético: " + label)


func _classify_tone(luminance: float, scene_average: float) -> Tone:
	var parameters: Dictionary[StringName, Variant] = MANGA.parameters
	var gain: float = clampf(parameters.get(&"adapt_key", 0.0) / maxf(scene_average, 0.001),
			parameters.get(&"adapt_min_gain", 1.0), parameters.get(&"adapt_max_gain", 1.0))
	var tone: float = luminance * gain
	if tone < parameters.get(&"shadow_limit", 0.0):
		return Tone.INK
	if tone < parameters.get(&"dots_limit", 0.0):
		return Tone.DOTS
	if tone < parameters.get(&"paper_limit", 0.0):
		return Tone.HATCH
	return Tone.PAPER


func _check_layer_material() -> void:
	var arena := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	var dimension: Node = root.get_node("Dimension")
	dimension.force_layer(2)
	var material: ShaderMaterial = _find_manga_material(dimension)
	_check(material != null, "a camada 2 exibe o filtro Mangá")
	if material != null:
		for key: StringName in MANGA.parameters:
			_check(material.get_shader_parameter(key) == MANGA.parameters[key],
					"o filtro aplica %s com o valor do recurso" % key)
	dimension.force_layer(0)
	arena.free()


func _find_manga_material(dimension: Node) -> ShaderMaterial:
	for layer: Node in dimension.get_children():
		if layer is not CanvasLayer:
			continue
		for child: Node in layer.get_children():
			var rect := child as ColorRect
			if rect == null or not rect.visible:
				continue
			var material := rect.material as ShaderMaterial
			if material != null and material.shader == MANGA_SHADER:
				return material
	return null
