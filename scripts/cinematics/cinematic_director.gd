class_name CinematicDirector
extends Node

signal cinematic_started(cinematic: Cinematic)
signal cinematic_finished(cinematic: Cinematic, skipped: bool)

@export var opening: Cinematic
@export var hold: Array[NodePath] = []
@export var hide_during: Array[NodePath] = []

static var _opening_seen: bool = false
var _film: Cinematic
var _index: int = -1
var _elapsed: float
var _total: float
var _hero: PlayerController
var _rig: CameraRig
var _rig_rotation: Vector3
var _physics_enabled: bool
var _input_enabled: bool
var _unhandled_enabled: bool
var _rig_enabled: bool
var _held: Dictionary[Node, int] = {}
var _hidden: Dictionary[Node, bool] = {}
var _previous: Camera3D
var _camera: Camera3D
var _layer: CanvasLayer
var _overlay: Overlay
var _blend_origin: Transform3D
var _blend_fov: float


func _ready() -> void:
	set_physics_process(false)
	set_process_input(false)
	if opening and Engine.get_main_loop().get_script() == null:
		get_tree().process_frame.connect(_play_opening, CONNECT_ONE_SHOT)


func _play_opening() -> void:
	if not _opening_seen and not Dimension.is_2d():
		play(opening)


func is_playing() -> bool:
	return _film != null


func current_shot() -> int:
	return _index


func play(cinematic: Cinematic) -> void:
	if _film or not cinematic or cinematic.shots.is_empty() or cinematic.shots.has(null):
		return
	if cinematic == opening and Dimension.is_2d():
		return
	_hero = get_tree().get_first_node_in_group(&"player") as PlayerController
	_previous = get_viewport().get_camera_3d()
	if not _hero or not _previous:
		return
	_film = cinematic
	if cinematic == opening:
		_opening_seen = true
	_rig = _hero.get_node(^"CameraRig")
	_rig_rotation = _rig.global_rotation
	_rig_enabled = _rig.is_processing()
	_rig.set_process(false)
	_physics_enabled = _hero.is_physics_processing()
	_input_enabled = _hero.is_processing_input()
	_unhandled_enabled = _hero.is_processing_unhandled_input()
	_hero.set_physics_process(false)
	_hero.set_process_input(false)
	_hero.set_process_unhandled_input(false)
	_hero.velocity = Vector3.ZERO
	for shot in _film.shots:
		if shot.hero_walk:
			_place_hero(shot, shot.hero_from)
			break
		if shot.rail_space == CinematicShot.Space.HERO or shot.look_space == CinematicShot.Space.HERO:
			break
	for path in hold:
		var node := get_node(path)
		if not _held.has(node):
			_held[node] = node.process_mode
			node.process_mode = Node.PROCESS_MODE_DISABLED
	for path in hide_during:
		var node := get_node(path)
		if not _hidden.has(node):
			_hidden[node] = node.get(&"visible")
			node.set(&"visible", false)
	_camera = Camera3D.new()
	_camera.cull_mask = _previous.cull_mask
	_camera.near = _previous.near
	_camera.far = _previous.far
	_camera.environment = _previous.environment
	_camera.attributes = _previous.attributes
	_camera.compositor = _previous.compositor
	add_child(_camera)
	_camera.make_current()
	_layer = CanvasLayer.new()
	_layer.layer = 120
	add_child(_layer)
	_overlay = Overlay.new()
	_overlay.film = cinematic
	_layer.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_total = 0.0
	_begin_shot(0)
	set_process_input(true)
	set_physics_process(true)
	cinematic_started.emit(cinematic)


func _place_hero(shot: CinematicShot, point: Vector3) -> void:
	var direction := shot.hero_to - shot.hero_from
	if not Vector2(direction.x, direction.z).is_zero_approx():
		_hero.get_node(^"Visual").rotation.y = atan2(-direction.x, -direction.z)
	_hero.global_position = _on_ground(point)
	_hero.velocity = Vector3.ZERO
	_hero.reset_physics_interpolation()


## O ponto apoiado no chão logo abaixo (ou acima, até meio metro). Os pontos dos dados
## ficam um pouco no ar, como o de nascimento; sem isso o herói parava flutuando e caía
## quando o jogo voltava.
func _on_ground(point: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.5, point + Vector3.DOWN * 2.0,
			_hero.collision_mask, [_hero.get_rid()])
	var hit := _hero.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position if hit else point


func _begin_shot(index: int) -> void:
	_index = index
	_elapsed = 0.0
	var shot := _film.shots[index]
	_blend_origin = _camera.global_transform
	_blend_fov = _camera.fov
	if shot.hero_walk:
		_place_hero(shot, shot.hero_from)
	_update_camera(shot)
	_camera.reset_physics_interpolation()
	_overlay.card = null
	_overlay.photo = null
	_overlay.visible = true
	_overlay.queue_redraw()
	if shot.card:
		if DisplayServer.get_name() == "headless":
			_show_card()
		else:
			RenderingServer.frame_post_draw.connect(_show_card, CONNECT_ONE_SHOT)


func _show_card() -> void:
	if DisplayServer.get_name() != "headless":
		var image := get_viewport().get_texture().get_image()
		if image and not image.is_empty():
			image.adjust_bcs(0.82, 1.0, 0.55)
			_overlay.photo = ImageTexture.create_from_image(image)
	_overlay.card = _film.shots[_index].card
	_overlay.card_time = 0.0
	_overlay.show()
	_overlay.queue_redraw()


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	var shot := _film.shots[_index]
	if shot.card and not _overlay.card:
		return
	var step := minf(delta, maxf(0.0, shot.duration - _elapsed))
	_elapsed += step
	_total += step
	if shot.hero_walk:
		var motion := (shot.hero_to - shot.hero_from) / maxf(shot.duration, 0.001)
		_hero.velocity.x = motion.x * step / delta
		_hero.velocity.z = motion.z * step / delta
	if shot.hero_walk or not _hero.is_on_floor():
		_hero.velocity.y -= _hero.stats.gravity * step
		_hero.move_and_slide()
	if not shot.card:
		_update_camera(shot)
	_overlay.time = _total
	_overlay.card_time += step
	_overlay.remaining = shot.duration - _elapsed if _index == _film.shots.size() - 1 else INF
	_overlay.queue_redraw()
	if _elapsed >= shot.duration:
		if shot.hero_walk:
			_place_hero(shot, shot.hero_to)
		if _index + 1 < _film.shots.size():
			_begin_shot(_index + 1)
		else:
			_finish(false)


func _update_camera(shot: CinematicShot) -> void:
	var blend := 0.0
	if _index > 0 and not shot.card and shot.transition == CinematicShot.Transition.BLEND:
		blend = minf(shot.blend_time, shot.duration)
	var t := clampf((_elapsed - blend) / maxf(shot.duration - blend, 0.001), 0, 1)
	if shot.ease_in_out:
		t = smoothstep(0, 1, t)
	var pos := shot.rail_from.lerp(shot.rail_to, t)
	var target := shot.look_from.lerp(shot.look_to, t)
	if shot.rail_space == CinematicShot.Space.HERO:
		pos += _hero.global_position
	if shot.look_space == CinematicShot.Space.HERO:
		target += _hero.global_position
	var pose := Transform3D(_camera.global_basis, pos)
	if not target.is_equal_approx(pos):
		var up := Vector3.UP
		if absf((target - pos).normalized().dot(up)) > 0.9999:
			up = Vector3.FORWARD
		pose = pose.looking_at(target, up)
	var lens := lerpf(shot.fov_from, shot.fov_to, t)
	if _elapsed < blend:
		var weight := _elapsed / blend
		pose = _blend_origin.interpolate_with(pose, weight)
		lens = lerpf(_blend_fov, lens, weight)
	_camera.global_transform = pose
	_camera.fov = lens


func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if _film.skippable and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			skip()


func skip() -> void:
	if _film and _film.skippable:
		_finish(true)


func _finish(skipped: bool) -> void:
	if RenderingServer.frame_post_draw.is_connected(_show_card):
		RenderingServer.frame_post_draw.disconnect(_show_card)
	for i in range(_film.shots.size() - 1, -1, -1):
		var shot := _film.shots[i]
		if shot.hero_walk:
			_place_hero(shot, shot.hero_to)
			break
	_rig.global_rotation = _rig_rotation
	if not Dimension.is_2d():
		_rig.global_position = _hero.global_position + Vector3.UP * _hero.stats.camera_height
	_rig.reset_physics_interpolation()
	_rig.set_process(_rig_enabled)
	_previous.make_current()
	remove_child(_camera)
	_camera.queue_free()
	remove_child(_layer)
	_layer.queue_free()
	_hero.set_physics_process(_physics_enabled)
	_hero.set_process_input(_input_enabled)
	_hero.set_process_unhandled_input(_unhandled_enabled)
	for node in _held:
		node.process_mode = _held[node]
	for node in _hidden:
		node.set(&"visible", _hidden[node])
	_held.clear()
	_hidden.clear()
	set_process_input(false)
	set_physics_process(false)
	var finished := _film
	_film = null
	_index = -1
	cinematic_finished.emit(finished, skipped)


class Overlay extends Control:
	const NAVY := Color(0.07, 0.09, 0.2)
	const GOLD := Color(1, 0.86, 0.2)
	var film: Cinematic
	var time: float
	var remaining: float = INF
	var card_time: float
	var card: CinematicCard
	var photo: Texture2D
	var font := SystemFont.new()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		font.font_names = PackedStringArray(["Impact", "Arial Black", "Segoe UI Black"])
		font.font_weight = 900

	func _draw() -> void:
		var h := size.y
		var screen := Rect2(Vector2.ZERO, size)
		if card:
			if photo:
				draw_texture_rect(photo, screen, false)
			else:
				draw_rect(screen, NAVY)
		var bar := h * film.letterbox * smoothstep(0, 0.4, minf(time, remaining))
		draw_rect(Rect2(0, 0, size.x, bar), Color.BLACK)
		draw_rect(Rect2(0, h - bar, size.x, bar), Color.BLACK)
		if card:
			_draw_card()
			if card_time < 0.08:
				draw_rect(screen, Color(Color.WHITE, 1.0 - card_time / 0.08))
		if film.fade_in > time:
			draw_rect(screen, Color(Color.BLACK, 1.0 - time / film.fade_in))
		if film.skippable and time >= 0.5:
			draw_string(ThemeDB.fallback_font, Vector2(0, h * 0.97), "Enter · pular",
					HORIZONTAL_ALIGNMENT_RIGHT, size.x - h * 0.035, maxi(12, roundi(h * 0.022)),
					Color(1, 1, 1, 0.76))

	func _draw_card() -> void:
		var h := size.y
		var w := size.x
		var slide := 1.0 - smoothstep(0, 0.15, card_time)
		draw_set_transform(Vector2(-w * slide, 0))
		var upper := Vector2(w * 0.75, h * 0.65)
		var lower := Vector2(w * 0.66, h * 0.93)
		draw_colored_polygon(PackedVector2Array([Vector2(0, upper.y), upper, lower,
				Vector2(0, lower.y)]), NAVY)
		draw_line(upper, lower, GOLD, maxf(2, h * 0.006), true)
		draw_string(font, Vector2(w * 0.04, h * 0.69), card.subtitle,
				HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(h * 0.028), GOLD)
		draw_string(font, Vector2(w * 0.04, h * 0.845), card.title,
				HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(h * 0.15))
		draw_string(ThemeDB.fallback_font, Vector2(w * 0.04, h * 0.901), card.phrase,
				HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(h * 0.032))
		draw_set_transform(Vector2.ZERO)
