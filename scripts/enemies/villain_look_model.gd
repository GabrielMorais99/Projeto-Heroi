class_name VillainLookModel
extends EnemyLookModel

# Vilão humano (tarefas 015 e 017): um corpo humanoide instanciado como filho
# (esqueleto humanoide padrão do Godot), repintado por dados. Ao entrar em cena
# este nó troca os materiais do corpo pelo toon_character.gdshader (usando as
# texturas do próprio modelo), fixa a expressão do rosto se o corpo tiver uma, e
# junta as bibliotecas de animação ao AnimationPlayer.

const CHARACTER_SHADER: Shader = preload("res://shaders/toon_character.gdshader")
const OUTLINE_SHADER: Shader = preload("res://shaders/outline.gdshader")

## Bibliotecas de animação (prefixo -> biblioteca) do mesmo esqueleto do corpo.
@export var libraries: Dictionary[StringName, AnimationLibrary] = {}
@export var styles: Array[CharacterSurfaceStyle] = []
## Expressão do rosto (animação de expressão do VRM) e o quanto ela pesa.
@export var expression: StringName = &"angry"
@export_range(0.0, 1.0) var expression_weight: float = 1.0
@export var outline_width: float = 0.008
## Traço de desenho no lugar da textura realista (ver toon_character.gdshader):
## quanto do detalhe fino some, em quantos degraus cai a luz pintada na textura,
## a saturação das cores e os degraus da luz da cena.
@export_range(0.0, 1.0) var flatten: float = 0.0
@export var flatten_radius: float = 0.006
@export_range(2, 6) var tones: int = 3
@export var saturation: float = 1.0
@export_range(2, 4) var light_bands: int = 3
## Giro (graus) que desvira as mãos nas animações convertidas; as de prefixo
## `untwisted_prefix` (captura de movimento) já vêm certas.
@export var hand_twist: float = 90.0
@export var untwisted_prefix: String = "m/"
## Variação por indivíduo: um tom de pele sorteado e a altura (fração para mais ou para menos).
@export var skin_tones: Array[Color] = []
@export var height_jitter: float = 0.0
## Altura (m) do quadril do corpo para o qual as bibliotecas de animação foram feitas.
@export var animation_hips_height: float = 0.921

var _player: AnimationPlayer
var _painted: Array[MeshInstance3D] = []
var _twist: HeroBoneOffset
var _outlines: Array[ShaderMaterial] = []
var _surfaces: Array[ShaderMaterial] = []
var _outline_style: RealityStyle
var _outline_styled: bool = false


func _ready() -> void:
	var skeletons := find_children("*", "Skeleton3D", true, false)
	var players := find_children("*", "AnimationPlayer", true, false)
	if skeletons.is_empty() or players.is_empty():
		push_warning("VillainLookModel sem esqueleto ou AnimationPlayer.")
		return
	var skeleton := skeletons[0] as Skeleton3D
	_player = players[0] as AnimationPlayer
	for prefix: StringName in libraries:
		if not _player.has_animation_library(prefix):
			_player.add_animation_library(prefix, libraries[prefix])
	_apply_expression()
	_twist = HeroBoneOffset.new()
	_twist.name = &"HandTwist"
	for side: String in ["Left", "Right"]:
		_twist.offsets[StringName(side + "LowerArm")] = Vector3(hand_twist * 0.5, 0, 0)
		_twist.offsets[StringName(side + "Hand")] = Vector3(hand_twist * 0.5, 0, 0)
	skeleton.add_child(_twist)
	var hips_fit := HipsFit.new()
	hips_fit.name = &"HipsFit"
	hips_fit.source_height = animation_hips_height
	skeleton.add_child(hips_fit)
	var tone := Color.WHITE
	if not skin_tones.is_empty():
		tone = skin_tones.pick_random()
	if height_jitter > 0.0:
		scale *= 1.0 + randf_range(-height_jitter, height_jitter)
	for node: Node in skeleton.find_children("*", "MeshInstance3D", true, false):
		_paint(node as MeshInstance3D, tone)


func _process(delta: float) -> void:
	if not _outline_styled or Dimension.current_style != _outline_style:
		_style_outline(Dimension.current_style)
	if _twist and _player:
		var mocap := String(_player.current_animation).begins_with(untwisted_prefix)
		_twist.influence = move_toward(_twist.influence, 0.0 if mocap else 1.0, delta * 8.0)


# Solta os materiais montados antes de as malhas serem destruídas: sem isso o
# renderizador de teste (headless) acusa material nulo quando o inimigo sai de cena.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	for instance: MeshInstance3D in _painted:
		if is_instance_valid(instance):
			for surface: int in instance.get_surface_override_material_count():
				instance.set_surface_override_material(surface, null)


# Cada dimensão pode pedir um contorno claro e mais largo, e clarear a roupa escura
# (dados do RealityStyle).
func _style_outline(style: RealityStyle) -> void:
	_outline_style = style
	_outline_styled = true
	var light := style != null and style.character_outline.a > 0.0
	var color := style.character_outline if light else Color.BLACK
	var width := outline_width * (style.character_outline_width if light else 1.0)
	for outline: ShaderMaterial in _outlines:
		outline.set_shader_parameter(&"outline_color", color)
		outline.set_shader_parameter(&"outline_width", width)
	var lift := style.character_lift if style else Color(0.0, 0.0, 0.0, 0.0)
	for surface: ShaderMaterial in _surfaces:
		surface.set_shader_parameter(&"lift_color", lift)


func _style_for(material_name: String) -> CharacterSurfaceStyle:
	for style: CharacterSurfaceStyle in styles:
		if style and style.match != "" and material_name.contains(style.match):
			return style
	return null


func _paint(instance: MeshInstance3D, tone: Color) -> void:
	if not instance.mesh:
		return
	_painted.append(instance)
	var outline := ShaderMaterial.new()
	outline.shader = OUTLINE_SHADER
	outline.set_shader_parameter(&"outline_width", outline_width)
	_outlines.append(outline)
	var shown := 0
	for surface: int in instance.mesh.get_surface_count():
		var source := instance.mesh.surface_get_material(surface)
		if not source:
			shown += 1
			continue
		# O estilo casa com "malha/material": corpos com um material só para várias
		# peças de roupa são pintados pelo nome da malha.
		var style := _style_for("%s/%s" % [instance.name, source.resource_name])
		if not style or not style.hidden:
			shown += 1
		var material := ShaderMaterial.new()
		material.shader = CHARACTER_SHADER
		_surfaces.append(material)
		material.set_shader_parameter(&"albedo_texture", _source_texture(source))
		material.set_shader_parameter(&"flatten", style.flatten if style and style.flatten >= 0.0 else flatten)
		material.set_shader_parameter(&"flatten_radius", flatten_radius)
		material.set_shader_parameter(&"tones", tones)
		material.set_shader_parameter(&"saturation", saturation)
		material.set_shader_parameter(&"bands", light_bands)
		if style:
			material.set_shader_parameter(&"alpha_cut", 2.0 if style.hidden else style.alpha_cut)
			material.set_shader_parameter(&"skin_split", style.skin_split)
			material.set_shader_parameter(&"albedo", style.skin_tint * tone if style.skin_split else Color.WHITE)
			material.set_shader_parameter(&"cloth_color", style.color * tone if style.toned else style.color)
			material.set_shader_parameter(&"recolor", style.recolor)
			material.set_shader_parameter(&"gain", style.gain)
			material.set_shader_parameter(&"unlit", style.unlit)
			if style.mask.has_area():
				material.set_shader_parameter(&"mask_rect", Vector4(style.mask.position.x, style.mask.position.y,
						style.mask.end.x, style.mask.end.y))
				material.set_shader_parameter(&"mask_color", style.mask_color)
		# Sem estilo próprio a peça também leva contorno.
		if not style or (style.outline and not style.hidden):
			material.next_pass = outline
		instance.set_surface_override_material(surface, material)
	# Malha toda escondida sai de cena: o piscar de dano e o aviso trocam o material
	# inteiro (material_override) e redesenhariam a peça.
	if shown == 0:
		instance.visible = false


# Textura de cor do material original: MToon (VRM) ou material padrão.
func _source_texture(source: Material) -> Texture2D:
	if source is ShaderMaterial:
		return (source as ShaderMaterial).get_shader_parameter(&"_MainTex") as Texture2D
	if source is BaseMaterial3D:
		return (source as BaseMaterial3D).albedo_texture
	return null


# Fixa no rosto os blend shapes da animação de expressão do VRM.
func _apply_expression() -> void:
	if expression.is_empty() or expression_weight <= 0.0 or not _player.has_animation(expression):
		return
	var animation := _player.get_animation(expression)
	var base := _player.get_node(_player.root_node)
	for track: int in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_BLEND_SHAPE or animation.track_get_key_count(track) == 0:
			continue
		var path := animation.track_get_path(track)
		var mesh := base.get_node_or_null(NodePath(path.get_concatenated_names())) as MeshInstance3D
		if not mesh or path.get_subname_count() == 0:
			continue
		var shape := mesh.find_blend_shape_by_name(path.get_subname(0))
		if shape >= 0:
			var value: float = animation.track_get_key_value(track, animation.track_get_key_count(track) - 1)
			mesh.set_blend_shape_value(shape, value * expression_weight)
