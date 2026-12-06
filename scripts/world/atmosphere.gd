class_name Atmosphere
extends WorldEnvironment

const SKY_SHADER: Shader = preload("res://shaders/night_sky.gdshader")
const FILM_SHADER: Shader = preload("res://shaders/film_finish.gdshader")
const VIDEO_SECTION: String = "video"
const EFFECTS_KEY: String = "effects"

@export var settings: AtmosphereSettings
@export var settings_path: String = "user://config.cfg"

var _effects_enabled: bool = true
var _film_layer: CanvasLayer
var _film_material: ShaderMaterial


func _ready() -> void:
	add_to_group(&"atmosphere")
	if settings == null:
		settings = AtmosphereSettings.new()
	_build_environment()
	_build_film()
	var config := ConfigFile.new()
	if FileAccess.file_exists(settings_path) and config.load(settings_path) == OK:
		var saved: Variant = config.get_value(VIDEO_SECTION, EFFECTS_KEY, true)
		if saved is bool:
			_effects_enabled = saved
	Dimension.dimension_changed.connect(_on_dimension_changed)
	_apply_effects()


func is_effects_enabled() -> bool:
	return _effects_enabled


func set_effects_enabled(on: bool) -> void:
	_effects_enabled = on
	_apply_effects()
	var config := ConfigFile.new()
	if FileAccess.file_exists(settings_path) and config.load(settings_path) != OK:
		# Arquivo corrompido: recomeça do zero, senão a escolha nunca mais seria salva.
		push_warning("Preferências de vídeo ilegíveis em %s; o arquivo será recriado." % settings_path)
		config = ConfigFile.new()
	config.set_value(VIDEO_SECTION, EFFECTS_KEY, on)
	var error := config.save(settings_path)
	if error != OK:
		push_warning("Não foi possível salvar os efeitos de luz: %s." % error_string(error))


func _build_environment() -> void:
	# Cada cena tem seu próprio estado de efeitos, inclusive ao recarregar a arena.
	var env := environment.duplicate() as Environment if environment else Environment.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter(&"sky_top", settings.sky_top)
	sky_material.set_shader_parameter(&"sky_middle", settings.sky_middle)
	sky_material.set_shader_parameter(&"sky_horizon", settings.sky_horizon)
	sky_material.set_shader_parameter(&"cloud_base", settings.cloud_base)
	sky_material.set_shader_parameter(&"cloud_rim", settings.cloud_rim)
	sky_material.set_shader_parameter(&"moon_color", settings.moon_color)
	sky_material.set_shader_parameter(&"moon_radius", settings.moon_radius)
	sky_material.set_shader_parameter(&"moon_halo", settings.moon_halo)
	sky_material.set_shader_parameter(&"star_density", settings.star_density)
	sky_material.set_shader_parameter(&"star_brightness", settings.star_brightness)
	var sky := Sky.new()
	sky.sky_material = sky_material
	# O céu usa TIME (estrelas e nuvens), o que refaz a radiância a cada quadro;
	# o modo Real-Time é o caminho barato para isso, segundo a documentação.
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = settings.tonemap_mode
	env.tonemap_exposure = settings.tonemap_exposure
	env.tonemap_white = settings.tonemap_white
	env.tonemap_agx_white = settings.tonemap_white
	env.glow_hdr_threshold = settings.glow_hdr_threshold
	env.glow_hdr_scale = settings.glow_hdr_scale
	env.glow_bloom = settings.glow_bloom
	env.glow_blend_mode = settings.glow_blend_mode
	for level: int in range(7):
		env.set_glow_level(level, settings.glow_levels[level] if level < settings.glow_levels.size() else 0.0)
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = settings.fog_color
	env.fog_depth_begin = settings.fog_depth_begin
	env.fog_depth_end = settings.fog_depth_end
	env.fog_density = settings.fog_density
	env.fog_depth_curve = settings.fog_depth_curve
	env.fog_sky_affect = settings.fog_sky_affect
	env.volumetric_fog_sky_affect = settings.fog_sky_affect
	env.volumetric_fog_density = settings.volumetric_fog_density
	env.volumetric_fog_albedo = settings.volumetric_fog_albedo
	environment = env


func _build_film() -> void:
	_film_layer = CanvasLayer.new()
	_film_layer.name = "FilmFinish"
	_film_layer.layer = 4
	add_child(_film_layer)
	# Recopia a tela após o filtro 2D e a moldura da página.
	var copy := BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_film_layer.add_child(copy)
	_film_material = ShaderMaterial.new()
	_film_material.shader = FILM_SHADER
	_film_material.set_shader_parameter(&"vignette", settings.vignette)
	_film_material.set_shader_parameter(&"chromatic_aberration_px", settings.chromatic_aberration_px)
	var rect := ColorRect.new()
	rect.material = _film_material
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_film_layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _on_dimension_changed(_mode: Dimension.Mode) -> void:
	_apply_effects()


func _apply_effects() -> void:
	var in_2d := Dimension.is_2d()
	var fog_active := _effects_enabled and not in_2d
	environment.background_mode = Environment.BG_COLOR if in_2d else Environment.BG_SKY
	environment.background_color = settings.background_2d_color
	environment.glow_enabled = _effects_enabled
	environment.glow_intensity = settings.glow_intensity * (settings.glow_2d_scale if in_2d else 1.0)
	environment.fog_enabled = fog_active
	environment.volumetric_fog_enabled = fog_active and settings.volumetric_fog_enabled
	_film_layer.visible = _effects_enabled
	_film_material.set_shader_parameter(&"grain", settings.grain * (settings.grain_2d_scale if in_2d else 1.0))
