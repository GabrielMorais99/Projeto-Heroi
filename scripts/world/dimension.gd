extends Node

enum Mode { THREE_D, TWO_D }

signal dimension_changed(new_mode: Mode)

var mode: Mode = Mode.THREE_D
var stats: DimensionStats = preload("res://data/world/default_dimension_stats.tres")
var plane_axis: Vector3 = Vector3.RIGHT
var plane_origin: Vector3 = Vector3.ZERO

var _next_shift_usec: int = 0
var _filter: ColorRect
var _flash: ColorRect
var _flash_tween: Tween
var _hitstop_timer: SceneTreeTimer


func _ready() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 1
	add_child(overlay)
	var flat_material := ShaderMaterial.new()
	flat_material.shader = preload("res://shaders/flat_2d.gdshader")
	flat_material.set_shader_parameter("levels", stats.posterize_levels)
	flat_material.set_shader_parameter("saturation", stats.saturation_2d)
	_filter = _add_screen_rect(overlay)
	_filter.material = flat_material
	_filter.hide()
	_flash = _add_screen_rect(overlay)
	_flash.color.a = 0.0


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
	if is_2d():
		mode = Mode.THREE_D
	else:
		if absf(view_right.x) >= absf(view_right.z):
			plane_axis = Vector3.LEFT if view_right.x < 0.0 else Vector3.RIGHT
		else:
			plane_axis = Vector3.FORWARD if view_right.z < 0.0 else Vector3.BACK
		plane_origin = anchor
		mode = Mode.TWO_D
	_filter.visible = is_2d()
	_play_feedback()
	dimension_changed.emit(mode)
	return true


func _play_feedback() -> void:
	if _hitstop_timer:
		_hitstop_timer.timeout.disconnect(_end_hitstop)
	Engine.time_scale = stats.hitstop_scale
	_hitstop_timer = get_tree().create_timer(stats.hitstop_duration, true, false, true)
	_hitstop_timer.timeout.connect(_end_hitstop)

	if _flash_tween:
		_flash_tween.kill()
	_flash.color.a = stats.flash_alpha
	_flash_tween = create_tween().set_ignore_time_scale(true)
	_flash_tween.tween_property(_flash, "color:a", 0.0, stats.flash_duration)


func _end_hitstop() -> void:
	Engine.time_scale = 1.0
	_hitstop_timer = null


func _exit_tree() -> void:
	if _hitstop_timer:
		_end_hitstop()
