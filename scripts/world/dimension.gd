extends Node

enum Mode { THREE_D, TWO_D }

# Dimensões são camadas sobrepostas no mesmo mundo 3D (GDD 4.1, ADR-004).
# Camada 0 = Real (3D); camadas 1..N = dimensões 2D, cada uma com o estilo
# styles_2d[i - 1]. `layer` é a camada onde o herói está; golpes só conectam
# entre quem está na mesma camada (ver Hurtbox.layer).
signal dimension_changed(new_mode: Mode)
signal layer_changed(new_layer: int, previous_layer: int)
signal style_changed(style: RealityStyle)
signal shift_performed

const DEBUG_STYLES: Dictionary[StringName, RealityStyle] = {
	&"debug_style_1": preload("res://data/world/styles/neon_flat.tres"),
	&"debug_style_2": preload("res://data/world/styles/manga.tres"),
	&"debug_style_3": preload("res://data/world/styles/pop.tres"),
	&"debug_style_4": preload("res://data/world/styles/silhouette.tres"),
	&"debug_style_5": preload("res://data/world/styles/scribble.tres"),
	&"debug_style_6": null,
}

var mode: Mode = Mode.THREE_D
var layer: int = 0
var stats: DimensionStats = preload("res://data/world/default_dimension_stats.tres")
var plane_axis: Vector3 = Vector3.RIGHT
var plane_origin: Vector3 = Vector3.ZERO
var current_style: RealityStyle

var _next_shift_usec: int = 0
var _filter: ColorRect
var _flash: ColorRect
var _flash_tween: Tween


func _ready() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 1
	add_child(overlay)
	_filter = _add_screen_rect(overlay)
	_flash = _add_screen_rect(overlay)
	_flash.color.a = 0.0
	set_style(stats.style_set.style_3d if stats.style_set else null)
	set_process_unhandled_key_input(OS.is_debug_build())


func _unhandled_key_input(event: InputEvent) -> void:
	for action: StringName in DEBUG_STYLES:
		if event.is_action_pressed(action):
			set_style(DEBUG_STYLES[action])
			get_viewport().set_input_as_handled()
			return


## `announce` falso troca o filtro sem avisar (sem letreiro nem bônus): para as trocas rápidas de um efeito.
func set_style(style: RealityStyle, announce: bool = true) -> void:
	var changed := announce and current_style != style
	current_style = style
	RenderingServer.global_shader_parameter_set(&"silhouette_mode", 1.0 if style and style.silhouette_mode else 0.0)
	if style and style.shader:
		var material := ShaderMaterial.new()
		material.shader = style.shader
		for parameter: StringName in style.parameters:
			material.set_shader_parameter(parameter, style.parameters[parameter])
		_filter.material = material
		_filter.show()
	else:
		_filter.hide()
		_filter.material = null
	if changed:
		style_changed.emit(style)


func _add_screen_rect(layer: CanvasLayer) -> ColorRect:
	var rect := ColorRect.new()
	layer.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func is_2d() -> bool:
	return mode == Mode.TWO_D


func layer_count() -> int:
	return 1 + (stats.style_set.styles_2d.size() if stats.style_set else 0)


func layer_mode(target_layer: int) -> Mode:
	return Mode.THREE_D if target_layer == 0 else Mode.TWO_D


func layer_style(target_layer: int) -> RealityStyle:
	if not stats.style_set:
		return null
	if target_layer == 0:
		return stats.style_set.style_3d
	return stats.style_set.styles_2d[(target_layer - 1) % stats.style_set.styles_2d.size()]


func layer_name(target_layer: int) -> String:
	var style := layer_style(target_layer)
	if target_layer == 0 or style == null:
		return "Real"
	return style.display_name


func project_to_plane(p: Vector3) -> Vector3:
	var on_axis := plane_origin + plane_axis * (p - plane_origin).dot(plane_axis)
	on_axis.y = p.y
	return on_axis


func request_shift(anchor: Vector3, view_right: Vector3) -> bool:
	return request_shift_to((layer + 1) % maxi(layer_count(), 1), anchor, view_right)


# Estalo para uma camada específica (seletor de dimensões). O plano 2D é
# definido ao sair do Real; trocar entre camadas 2D mantém o mesmo plano.
func request_shift_to(target_layer: int, anchor: Vector3, view_right: Vector3) -> bool:
	var now := Time.get_ticks_usec()
	target_layer = clampi(target_layer, 0, layer_count() - 1)
	if now < _next_shift_usec or target_layer == layer:
		return false
	_next_shift_usec = now + roundi(stats.shift_cooldown * 1_000_000)
	if not is_2d() and target_layer != 0:
		if absf(view_right.x) >= absf(view_right.z):
			plane_axis = Vector3.LEFT if view_right.x < 0.0 else Vector3.RIGHT
		else:
			plane_axis = Vector3.FORWARD if view_right.z < 0.0 else Vector3.BACK
		plane_origin = anchor
	_set_layer(target_layer)
	_play_feedback()
	shift_performed.emit()
	return true


func force_mode(new_mode: Mode) -> void:
	if new_mode == Mode.THREE_D:
		force_layer(0)
	elif not is_2d():
		force_layer(1)


func force_layer(new_layer: int) -> void:
	new_layer = clampi(new_layer, 0, layer_count() - 1)
	if new_layer != layer:
		_set_layer(new_layer)


func _set_layer(new_layer: int) -> void:
	var previous_layer := layer
	var previous_mode := mode
	layer = new_layer
	mode = layer_mode(new_layer)
	RenderingServer.global_shader_parameter_set(&"outline_scale", 1.6 if is_2d() else 1.0)
	set_style(layer_style(new_layer))
	if mode != previous_mode:
		dimension_changed.emit(mode)
	layer_changed.emit(layer, previous_layer)


func _play_feedback() -> void:
	TimeControl.hitstop(stats.hitstop_duration, stats.hitstop_scale)

	if _flash_tween:
		_flash_tween.kill()
	var tint := current_style.tint_flash if current_style else Color.WHITE
	_flash.color = Color(tint, tint.a * stats.flash_alpha)
	_flash_tween = create_tween().set_ignore_time_scale(true)
	_flash_tween.tween_property(_flash, "color:a", 0.0, stats.flash_duration)
