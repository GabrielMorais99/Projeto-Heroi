extends Node

enum Mode { THREE_D, TWO_D }

signal dimension_changed(new_mode: Mode)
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
var stats: DimensionStats = preload("res://data/world/default_dimension_stats.tres")
var plane_axis: Vector3 = Vector3.RIGHT
var plane_origin: Vector3 = Vector3.ZERO
var current_style: RealityStyle

var _next_style_index: int = 0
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


func set_style(style: RealityStyle) -> void:
	var changed := current_style != style
	current_style = style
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


func project_to_plane(p: Vector3) -> Vector3:
	var on_axis := plane_origin + plane_axis * (p - plane_origin).dot(plane_axis)
	on_axis.y = p.y
	return on_axis


func request_shift(anchor: Vector3, view_right: Vector3) -> bool:
	var now := Time.get_ticks_usec()
	if now < _next_shift_usec:
		return false
	_next_shift_usec = now + roundi(stats.shift_cooldown * 1_000_000)
	if not is_2d():
		if absf(view_right.x) >= absf(view_right.z):
			plane_axis = Vector3.LEFT if view_right.x < 0.0 else Vector3.RIGHT
		else:
			plane_axis = Vector3.FORWARD if view_right.z < 0.0 else Vector3.BACK
		plane_origin = anchor
	_apply_mode(Mode.THREE_D if is_2d() else Mode.TWO_D)
	_play_feedback()
	dimension_changed.emit(mode)
	shift_performed.emit()
	return true


func force_mode(new_mode: Mode) -> void:
	if mode == new_mode:
		return
	_apply_mode(new_mode)
	dimension_changed.emit(mode)


func _apply_mode(new_mode: Mode) -> void:
	mode = new_mode
	if mode == Mode.THREE_D:
		set_style(stats.style_set.style_3d if stats.style_set else null)
	elif stats.style_set and not stats.style_set.styles_2d.is_empty():
		var styles := stats.style_set.styles_2d
		var index := _next_style_index % styles.size()
		_next_style_index = (index + 1) % styles.size()
		set_style(styles[index])
	else:
		set_style(null)


func _play_feedback() -> void:
	TimeControl.hitstop(stats.hitstop_duration, stats.hitstop_scale)

	if _flash_tween:
		_flash_tween.kill()
	var tint := current_style.tint_flash if current_style else Color.WHITE
	_flash.color = Color(tint, tint.a * stats.flash_alpha)
	_flash_tween = create_tween().set_ignore_time_scale(true)
	_flash_tween.tween_property(_flash, "color:a", 0.0, stats.flash_duration)
