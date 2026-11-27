class_name ComicPage
extends Node

# O 2D como página de quadrinho (tarefa 019). Enquanto o herói está numa dimensão 2D:
# margem de papel, quadro com traço de nanquim, um quadrinho com o close do herói (ou do
# Intruso que acabou de rasgar a tela), título do capítulo e número da página. Entrar no
# 2D vira a página; voltar ao Real rasga a página; trocar entre dimensões vira de novo.
# Golpes que acertam no 2D soltam onomatopeias. Tudo é apresentação: nada de combate.

const TURN_TIME: float = 0.35
const TURN_BETWEEN_TIME: float = 0.25
const TEAR_TIME: float = 0.3
const CLOSE_ON_ALERT: float = 1.5
const INSET_SIZE := Vector2i(384, 256)
const LIGHT_SOUNDS: Array[String] = ["PÁ!", "VUSH!", "TÁ!", "PLÁ!"]
const HEAVY_SOUNDS: Array[String] = ["KRAK!", "TUM!", "BLAM!", "BUUM!"]
const SOUND_COLORS: Array[Color] = [Color(1.0, 0.86, 0.15), Color(1.0, 1.0, 1.0), Color(1.0, 0.35, 0.3), Color(0.4, 0.95, 1.0)]

## Número da edição mostrado no rodapé.
@export var issue: int = 1

var page_number: int = 0
var page_visible: bool:
	get:
		return _page_layer.visible

var _page_layer: CanvasLayer
var _inset_layer: CanvasLayer
var _turn_layer: CanvasLayer
var _frame: ColorRect
var _frame_material: ShaderMaterial
var _title: Label
var _footer: Label
var _inset: TextureRect
var _inset_view: SubViewport
var _inset_camera: Camera3D
var _turn: TextureRect
var _turn_material: ShaderMaterial
var _turn_tween: Tween
var _font: SystemFont
var _player: PlayerController
var _close_target: Node3D
var _close_left: float = 0.0
var _skeleton: Skeleton3D
var _head_bone: int = -1


func _ready() -> void:
	add_to_group(&"hud")
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Impact", "Arial Black", "Bahnschrift", "Arial"])
	_font.font_weight = 800
	_build_inset()
	_build_page()
	_build_turn()
	_set_page_visible(false)
	Dimension.layer_changed.connect(_on_layer_changed)
	get_viewport().size_changed.connect(_layout)
	var hero := get_tree().get_first_node_in_group(&"player")
	if hero:
		_watch_player(hero)
	_layout()


# --- Montagem -----------------------------------------------------------------------

# O close fica numa camada abaixo do filtro da dimensão, para ser desenhado no mesmo estilo.
func _build_inset() -> void:
	_inset_layer = CanvasLayer.new()
	_inset_layer.layer = 0
	add_child(_inset_layer)
	_inset_view = SubViewport.new()
	_inset_view.size = INSET_SIZE
	_inset_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_inset_view)
	_inset_camera = Camera3D.new()
	_inset_camera.fov = 32.0
	_inset_camera.near = 0.05
	_inset_view.add_child(_inset_camera)
	_inset = TextureRect.new()
	_inset.texture = _inset_view.get_texture()
	_inset.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_inset.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inset_layer.add_child(_inset)


func _build_page() -> void:
	_page_layer = CanvasLayer.new()
	_page_layer.layer = 2
	add_child(_page_layer)
	_frame = ColorRect.new()
	_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frame_material = ShaderMaterial.new()
	_frame_material.shader = preload("res://shaders/comic_page.gdshader")
	_frame.material = _frame_material
	_page_layer.add_child(_frame)
	_title = _make_label(30, HORIZONTAL_ALIGNMENT_CENTER)
	_page_layer.add_child(_title)
	_footer = _make_label(20, HORIZONTAL_ALIGNMENT_RIGHT)
	_page_layer.add_child(_footer)


func _build_turn() -> void:
	_turn_layer = CanvasLayer.new()
	# Acima do HUD: a imagem congelada já tem o HUD antigo, que vira ou rasga junto.
	_turn_layer.layer = 6
	add_child(_turn_layer)
	_turn = TextureRect.new()
	_turn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_turn.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_turn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turn_material = ShaderMaterial.new()
	_turn_material.shader = preload("res://shaders/comic_turn.gdshader")
	_turn.material = _turn_material
	_turn.hide()
	_turn_layer.add_child(_turn)


func _make_label(size: int, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", _font)
	label.add_theme_font_size_override(&"font_size", size)
	return label


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	var margin := roundf(size.y * 0.037)
	var inset_width := roundf(size.x * 0.2)
	var inset_rect := Rect2(size.x - margin - 22.0 - inset_width, margin + 22.0, inset_width, roundf(inset_width * 2.0 / 3.0))
	_inset.position = inset_rect.position
	_inset.size = inset_rect.size
	_frame_material.set_shader_parameter(&"screen_px", size)
	_frame_material.set_shader_parameter(&"margin_px", margin)
	_frame_material.set_shader_parameter(&"border_px", maxf(4.0, size.y * 0.0065))
	_frame_material.set_shader_parameter(&"inset_rect", Vector4(inset_rect.position.x, inset_rect.position.y, inset_rect.size.x, inset_rect.size.y))
	_title.position = Vector2(0.0, 0.0)
	_title.size = Vector2(size.x, margin)
	_footer.position = Vector2(0.0, size.y - margin)
	_footer.size = Vector2(size.x - margin, margin)
	_turn_material.set_shader_parameter(&"aspect", size.x / maxf(size.y, 1.0))


# --- Dimensões ----------------------------------------------------------------------

func _on_layer_changed(new_layer: int, previous_layer: int) -> void:
	var snapshot := _capture()
	if previous_layer == 0 and new_layer != 0:
		page_number += 1
		_apply_style(new_layer)
		_set_page_visible(true)
		_play_transition(snapshot, 0, TURN_TIME)
	elif new_layer == 0:
		_set_page_visible(false)
		_play_transition(snapshot, 1, TEAR_TIME)
	else:
		_apply_style(new_layer)
		_play_transition(snapshot, 0, TURN_BETWEEN_TIME)


func _apply_style(layer: int) -> void:
	var style := Dimension.layer_style(layer)
	var paper := style.page_paper if style else Color(0.96, 0.93, 0.84)
	var ink := style.page_ink if style else Color(0.05, 0.04, 0.07)
	_frame_material.set_shader_parameter(&"paper", paper)
	_frame_material.set_shader_parameter(&"ink", ink)
	_turn_material.set_shader_parameter(&"paper", paper)
	_turn_material.set_shader_parameter(&"ink", ink)
	for label: Label in [_title, _footer]:
		label.add_theme_color_override(&"font_color", ink)
	_title.text = "CAPÍTULO: %s" % Dimension.layer_name(layer).to_upper()
	_footer.text = "Nº %d  ·  p. %d" % [issue, page_number]


func _set_page_visible(active: bool) -> void:
	_page_layer.visible = active
	_inset_layer.visible = active
	_inset_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if active:
		_inset_camera.make_current()


# Imagem do último quadro desenhado (antes da troca), para a página virar ou rasgar.
func _capture() -> Texture2D:
	if DisplayServer.get_name() == "headless":
		return null
	var image := get_viewport().get_texture().get_image()
	if not image or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)


func _play_transition(snapshot: Texture2D, mode: int, duration: float) -> void:
	if _turn_tween:
		_turn_tween.kill()
	_turn_material.set_shader_parameter(&"mode", mode)
	_turn_material.set_shader_parameter(&"progress", 0.0)
	if snapshot:
		_turn.texture = snapshot
		_turn_material.set_shader_parameter(&"snapshot", snapshot)
		_turn.show()
	_turn_tween = create_tween().set_ignore_time_scale(true)
	_turn_tween.tween_method(_set_turn_progress, 0.0, 1.0, duration) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_turn_tween.tween_callback(_turn.hide)


func _set_turn_progress(value: float) -> void:
	_turn_material.set_shader_parameter(&"progress", value)


func is_transitioning() -> bool:
	return _turn_tween != null and _turn_tween.is_running()


# --- Close do quadrinho -------------------------------------------------------------

## Chamado pelo grupo "hud" quando um Intruso rasga a tela: o quadrinho mostra o rosto dele.
func show_alert(_text: String) -> void:
	_close_target = _nearest_enemy()
	_close_left = CLOSE_ON_ALERT if _close_target else 0.0


func _process(delta: float) -> void:
	if not _page_layer.visible:
		return
	_close_left = maxf(0.0, _close_left - delta / maxf(Engine.time_scale, 0.01))
	if _close_left == 0.0 or not is_instance_valid(_close_target):
		_close_target = null
	var hero := _hero()
	if not hero:
		return
	var subject: Node3D = _close_target if _close_target else hero
	var head := _head_of(subject)
	var facing := -subject.global_basis.z
	if subject == hero:
		facing = hero.facing_direction
	elif subject.get_node_or_null(^"Visual"):
		facing = -(subject.get_node(^"Visual") as Node3D).global_basis.z
	facing.y = 0.0
	facing = facing.normalized() if not facing.is_zero_approx() else Vector3.BACK
	# De frente para o rosto, um pouco de lado e de baixo, como um close de HQ.
	var side := facing.cross(Vector3.UP).normalized()
	_inset_camera.global_position = head + facing * 1.1 + side * 0.35 - Vector3.UP * 0.08
	_inset_camera.look_at(head, Vector3.UP)


func _hero() -> PlayerController:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as PlayerController
		_skeleton = null
	return _player


func _head_of(subject: Node3D) -> Vector3:
	var skeleton: Skeleton3D = null
	if subject == _player:
		if not is_instance_valid(_skeleton):
			_skeleton = _find_skeleton(subject)
			_head_bone = _skeleton.find_bone("Head") if _skeleton else -1
		skeleton = _skeleton
	else:
		skeleton = _find_skeleton(subject)
	var bone := _head_bone if subject == _player else (skeleton.find_bone("Head") if skeleton else -1)
	if skeleton and bone >= 0:
		return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
	return subject.global_position + Vector3.UP * 1.6


func _find_skeleton(subject: Node) -> Skeleton3D:
	var found := subject.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null


func _nearest_enemy() -> Node3D:
	var hero := _hero()
	if not hero:
		return null
	var best: Node3D = null
	var best_distance := INF
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if not enemy or not enemy.visible:
			continue
		var distance := enemy.global_position.distance_to(hero.global_position)
		if distance < best_distance:
			best_distance = distance
			best = enemy
	return best


# --- Onomatopeias -------------------------------------------------------------------

func _enter_tree() -> void:
	get_tree().node_added.connect(_watch_player)


func _watch_player(node: Node) -> void:
	if node is PlayerController and not (node as PlayerController).attack_hit.is_connected(_on_attack_hit):
		(node as PlayerController).attack_hit.connect(_on_attack_hit)


func _on_attack_hit(attack: AttackData, target: Hurtbox) -> void:
	if not Dimension.is_2d() or not _page_layer.visible or not is_instance_valid(target):
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var at := target.global_position + Vector3.UP * 1.3
	if camera.is_position_behind(at):
		return
	var heavy := String(attack.id).contains("heavy") or String(attack.id).contains("launcher") \
			or String(attack.id).contains("3")
	var words: Array[String] = HEAVY_SOUNDS if heavy else LIGHT_SOUNDS
	spawn_sound(words.pick_random(), camera.unproject_position(at), heavy)


## Onomatopeia de HQ que cresce, inclinada, e some em 0,4 s (tempo real).
func spawn_sound(text: String, screen_position: Vector2, heavy: bool = false) -> Label:
	var label := _make_label(64 if heavy else 46, HORIZONTAL_ALIGNMENT_CENTER)
	label.text = text
	label.add_theme_color_override(&"font_color", SOUND_COLORS.pick_random())
	label.add_theme_color_override(&"font_outline_color", Color(0.03, 0.02, 0.05))
	label.add_theme_constant_override(&"outline_size", 16 if heavy else 12)
	_page_layer.add_child(label)
	label.size = Vector2(320.0, 100.0)
	label.pivot_offset = label.size * 0.5
	label.position = screen_position - label.pivot_offset + Vector2(randf_range(-30.0, 30.0), -30.0)
	label.rotation = deg_to_rad(randf_range(-16.0, 16.0))
	label.scale = Vector2.ONE * 0.4
	var pop := label.create_tween().set_ignore_time_scale(true)
	pop.tween_property(label, ^"scale", Vector2.ONE * (1.2 if heavy else 1.05), 0.08) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(label, ^"scale", Vector2.ONE, 0.08)
	pop.tween_interval(0.12)
	pop.tween_property(label, ^"modulate:a", 0.0, 0.14)
	pop.tween_callback(label.queue_free)
	return label
