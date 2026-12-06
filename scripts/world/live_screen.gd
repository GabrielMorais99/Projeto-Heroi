class_name LiveScreen
extends Node3D

# Telão ao vivo da praça (tarefa 048): a luta pela câmera de um drone (047), com
# tag de AO VIVO, tarja do herói no Índice e mini placar, como uma transmissão.
#
# É uma segunda renderização do mundo, então o custo manda: a imagem só é refeita
# até `fps` vezes por segundo, em tempo real, e só com o telão na tela e a câmera
# do jogo perto. Fora disso a textura fica com a última imagem.

const SHADER := preload("res://shaders/live_screen.gdshader")
const RED := Color(0.95, 0.16, 0.22)
const YELLOW := Color(1.0, 0.86, 0.2)
const WHITE := Color(0.93, 0.97, 1.0)
const PANEL := Color(0.03, 0.05, 0.12, 0.72)
const BAND := Color(0.07, 0.16, 0.36, 0.9)
## Golpe forte: o flash de um drone puxa o corte para ele se o último foi há mais que isto.
const FLASH_CUT_AFTER_USEC: int = 1_500_000

@export var size: Vector2 = Vector2(12.0, 5.0)
@export var resolution: Vector2i = Vector2i(480, 200)
@export var fps: float = 24.0
@export var max_distance: float = 110.0
@export var cut_every: float = 7.0
## Camada visual do quad: a câmera da transmissão não a vê, para o telão não se filmar.
@export_range(1, 20) var screen_layer: int = 20
@export var ranking: HeroRanking = preload("res://data/world/hero_ranking.tres")

## Só para o teste: quantas imagens o telão pediu.
var renders: int = 0

var _viewport: SubViewport
var _camera: Camera3D
var _screen: MeshInstance3D
var _notifier: VisibleOnScreenNotifier3D
var _drones: Array[CameraDrone] = []
var _active: CameraDrone
var _last_cut: int = 0
var _last_render: int = -1_000_000_000
var _dot: Label
var _lower: Label
var _board: Array[Label] = []


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "Viewport"
	_viewport.size = resolution
	_viewport.own_world_3d = false
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_viewport.positional_shadow_atlas_size = 0
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)

	_camera = Camera3D.new()
	_camera.name = "Camera"
	# Teleobjetiva leve: a 50° o herói sumia na praça; a 34° ele enche o quadro sem
	# perder quem está lutando com ele.
	_camera.fov = 34.0
	_camera.near = 0.1
	_camera.far = 260.0
	_camera.cull_mask = 0xFFFFF & ~(1 << (screen_layer - 1))
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_viewport.add_child(_camera)
	_camera.current = true

	var quad := QuadMesh.new()
	quad.size = size
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter(&"feed", _viewport.get_texture())
	material.set_shader_parameter(&"feed_size", Vector2(resolution))
	_screen = MeshInstance3D.new()
	_screen.name = "Screen"
	_screen.mesh = quad
	_screen.material_override = material
	_screen.position = Vector3(0.0, 0.0, 0.02)
	_screen.layers = 1 << (screen_layer - 1)
	_screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_screen)

	_notifier = VisibleOnScreenNotifier3D.new()
	_notifier.name = "OnScreen"
	_notifier.aabb = AABB(Vector3(-size.x * 0.5, -size.y * 0.5, 0.0), Vector3(size.x, size.y, 0.05))
	# Na mesma camada do quad: a câmera da transmissão não conta como "na tela".
	_notifier.layers = _screen.layers
	_screen.add_child(_notifier)

	_build_overlay()
	Trust.trust_changed.connect(_on_trust_changed)
	_refresh(Trust.value)

	get_tree().node_added.connect(_on_node_added)
	for node: Node in get_tree().root.find_children("*", "Node3D", true, false):
		_on_node_added(node)
	_last_cut = Time.get_ticks_usec()
	_aim()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	# Corte a cada `cut_every` s. Drone ativo sumiu (sem espaço atrás da luta, ou a
	# câmera do jogo girou e ele trocou de lado): corta já para outro à vista. Sem
	# nenhum à vista, o telão segura o último enquadramento até um voltar.
	if not _shown(_active) or now - _last_cut >= int(cut_every * 1_000_000.0):
		var next := _next_drone()
		if next != null:
			_cut(next, now)
	_aim()
	_dot.visible = now % 1_000_000 < 500_000
	var due := now - _last_render >= int(1_000_000.0 / maxf(fps, 1.0))
	if due and wants_render(_notifier.is_on_screen(), get_viewport().get_camera_3d()):
		_last_render = now
		renders += 1
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## Vale gastar uma imagem? Só com o telão na tela, visto de frente, com a câmera do
## jogo perto e fora da Silhueta (lá o telão vira papel chapado). Fica separado do
## relógio para o teste, que roda sem tela.
func wants_render(on_screen: bool, camera: Camera3D) -> bool:
	if not on_screen or camera == null or _silhouette():
		return false
	var normal := _screen.global_basis.z
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		# Raios paralelos: vale para onde a câmera olha (−Z), não onde ela está.
		return camera.global_basis.z.dot(normal) > 0.0
	var to_camera := camera.global_position - _screen.global_position
	return to_camera.dot(normal) > 0.0 and to_camera.length() <= max_distance


func _silhouette() -> bool:
	var style: RealityStyle = Dimension.current_style
	return style != null and style.silhouette_mode


func _shown(drone: CameraDrone) -> bool:
	return drone != null and is_instance_valid(drone) and drone.visible


## Corte seco para `drone`.
func _cut(drone: CameraDrone, now: int) -> void:
	_active = drone
	_last_cut = now
	_aim()


func _aim() -> void:
	if _shown(_active):
		_camera.global_transform = _active.lens_transform()
	elif _active == null:
		# Nenhum drone ainda (ou cena sem enxame): plano fixo do alto do próprio
		# telão, olhando para o centro da praça.
		var from := _screen.global_transform * Vector3(0.0, size.y * 0.5 + 1.5, 2.0)
		var center := (owner as Node3D).global_position if owner is Node3D else Vector3.ZERO
		if not from.is_equal_approx(center):
			_camera.global_transform = Transform3D.IDENTITY.translated(from).looking_at(center, Vector3.UP)


func _next_drone() -> CameraDrone:
	var start := _drones.find(_active)
	for step: int in range(1, _drones.size() + 1):
		var drone := _drones[(start + step) % _drones.size()]
		if drone.visible:
			return drone
	return null


func _on_node_added(node: Node) -> void:
	var drone := node as CameraDrone
	if drone == null or _drones.has(drone):
		return
	_drones.append(drone)
	drone.flashed.connect(_on_flashed.bind(drone))
	drone.tree_exiting.connect(_on_drone_exiting.bind(drone))


func _on_drone_exiting(drone: CameraDrone) -> void:
	_drones.erase(drone)
	if drone == _active:
		_active = null


func _on_flashed(drone: CameraDrone) -> void:
	var now := Time.get_ticks_usec()
	if drone != _active and drone.visible and now - _last_cut > FLASH_CUT_AFTER_USEC:
		_cut(drone, now)


func _on_trust_changed(value: float, _delta: float, _reason: StringName) -> void:
	_refresh(value)


func _refresh(player_trust: float) -> void:
	if ranking == null:
		return
	var standings := ranking.standings(player_trust)
	var place := 0
	for index: int in standings.size():
		if standings[index][2]:
			place = index
	_lower.text = "Nº %d  %s  ·  ÍNDICE %d" % [place + 1, ranking.player_name, roundi(player_trust)]
	for row: int in _board.size():
		var label := _board[row]
		if row >= standings.size():
			label.text = ""
			continue
		var entry: Array = standings[row]
		label.text = "%d  %s  %d" % [row + 1, entry[0], roundi(entry[1])]
		label.add_theme_color_override(&"font_color", YELLOW if entry[2] else WHITE)


# --- sobreposição da transmissão (Controls no próprio SubViewport) ------------------

func _build_overlay() -> void:
	var overlay := Control.new()
	overlay.name = "Overlay"
	overlay.size = Vector2(resolution)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport.add_child(overlay)
	var w := float(resolution.x)
	var h := float(resolution.y)

	_rect(overlay, Rect2(8, 8, 104, 26), PANEL)
	_dot = _label(overlay, "●", Rect2(14, 8, 18, 26), 16, RED)
	_label(overlay, "AO VIVO", Rect2(32, 8, 80, 26), 18, RED)
	_rect(overlay, Rect2(w - 170, 8, 162, 26), PANEL)
	_label(overlay, "PRAÇA DO ÍNDICE", Rect2(w - 170, 8, 162, 26), 16, WHITE, HORIZONTAL_ALIGNMENT_CENTER)

	_rect(overlay, Rect2(w - 150, 44, 142, 72), PANEL)
	for row: int in 3:
		_board.append(_label(overlay, "", Rect2(w - 142, 47 + row * 22, 130, 22), 14, WHITE))

	_rect(overlay, Rect2(0, h - 42, w, 34), BAND)
	_rect(overlay, Rect2(0, h - 42, 8, 34), YELLOW)
	_lower = _label(overlay, "", Rect2(18, h - 42, w - 30, 34), 21, WHITE)


func _rect(parent: Control, area: Rect2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.position = area.position
	rect.size = area.size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


func _label(parent: Control, text: String, area: Rect2, font_size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text
	label.position = area.position
	label.size = area.size
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label.add_theme_constant_override(&"outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label
