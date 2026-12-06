class_name HeroLook
extends Node

# Visual de anime do herói (tarefa 049): o terno branco de nº 1 pintado por
# tools/paint_hero_suit.py e a sombra dura do MToon, com contorno de nanquim e
# brilho em faixa no cabelo.
#
# Ajusta os materiais do próprio modelo importado (recursos compartilhados do
# .vrm), e não por override. Fica antes do HeroVisual na árvore: o _ready dele roda
# primeiro, e o piscar de dano, o Desenho e o cabelo branco da transformação já
# partem do visual novo. Os valores são absolutos: aplicar de novo não muda nada.

const TEXTURES := "res://assets/textures/hero/"
## Pedaço do nome do material → prefixo da textura pintada.
const SUITS: Dictionary[String, String] = {
	"Tops_01_CLOTH_01": "tops_01",
	"Tops_01_CLOTH_02": "tops_02",
	"Bottoms_01_CLOTH": "bottoms",
	"Shoes_01_CLOTH": "shoes",
	# Corpo: pele como está e a camiseta azul-marinho com o "[1]" dourado no peito.
	"Body_00_SKIN": "body",
}

@export var model_scene: PackedScene
@export_range(0.0, 1.0) var toony: float = 0.95
@export var cloth_shift: float = -0.1
## A pele fica quase sempre clara: sombra dura feia no rosto é pior que nenhuma.
@export var skin_shift: float = -0.35
@export var skin_shade: Color = Color("#E9B7B4")
@export var rim_color: Color = Color("#9FB6FF")
## Intensidade da borda de luz, em luz linear (0,1 ≈ 35% do brilho percebido).
@export_range(0.0, 1.0) var rim_strength: float = 0.1
@export var rim_power: float = 4.0
@export var rim_lift: float = 0.1
@export_range(0.0, 1.0) var rim_lighting_mix: float = 0.5
## Contorno em coordenadas de mundo, na unidade do MToon (centímetros).
@export var outline_cm: float = 0.32
@export var hair_outline_cm: float = 0.22
@export var outline_color: Color = Color("#11132A")
## Brilho da faixa do cabelo, em luz linear.
@export_range(0.0, 1.0) var hair_shine: float = 0.1

## Texturas pintadas já com mipmaps, uma vez por caminho. O .import delas vem sem
## mipmaps, e o terno serrilharia de longe (a câmera fica a uns 6 m do herói).
static var _textures: Dictionary[String, Texture2D] = {}


func _ready() -> void:
	if model_scene == null:
		return
	var model := model_scene.instantiate()
	apply(model)
	model.free()


## Aplica o visual em todas as malhas MToon de `model` (e, por tabela, em toda
## instância do mesmo modelo, porque os materiais são compartilhados).
func apply(model: Node) -> void:
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for index: int in mesh.get_surface_count():
			var material := mesh.surface_get_material(index) as ShaderMaterial
			if is_mtoon(material):
				_style(material)


static func is_mtoon(material: Material) -> bool:
	var shader := (material as ShaderMaterial).shader if material is ShaderMaterial else null
	return shader != null and shader.resource_path.contains("Godot-MToon-Shader")


## Textura pintada com a cadeia de mipmaps gerada na hora. Sem tela (testes,
## headless) não há imagem para ler, e fica a textura importada. A meta
## `source_path` guarda de onde ela veio nos dois casos.
static func painted_texture(path: String) -> Texture2D:
	if _textures.has(path):
		return _textures[path]
	var texture: Texture2D = load(path)
	if DisplayServer.get_name() != "headless":
		var image := texture.get_image()
		if image != null and not image.is_empty():
			if image.is_compressed():
				image.decompress()
			if not image.has_mipmaps():
				image.generate_mipmaps()
			texture = ImageTexture.create_from_image(image)
	texture.set_meta(&"source_path", path)
	_textures[path] = texture
	return texture


func _style(material: ShaderMaterial) -> void:
	var material_name := material.resource_name
	var skin := material_name.contains("_SKIN")
	var hair := material_name.contains("_HAIR")
	# Olhos, boca, cílios e sobrancelha: desenho chapado, sem borda de luz.
	var face_detail := material_name.contains("_EYE") or material_name.contains("_FACE")
	var painted := false
	for key: String in SUITS:
		if material_name.contains(key):
			painted = true
			material.set_shader_parameter(&"_MainTex", painted_texture(TEXTURES + SUITS[key] + "_base.png"))
			material.set_shader_parameter(&"_ShadeTexture", painted_texture(TEXTURES + SUITS[key] + "_shade.png"))
			# A cor da sombra já está pintada na textura _shade.
			material.set_shader_parameter(&"_ShadeColor", Color.WHITE)

	material.set_shader_parameter(&"_ShadeToony", toony)
	if skin:
		material.set_shader_parameter(&"_ShadeShift", skin_shift)
		if not painted:
			material.set_shader_parameter(&"_ShadeColor", skin_shade)
	elif face_detail:
		# Sempre no claro: a sombra dura cortava a boca e os olhos ao meio.
		material.set_shader_parameter(&"_ShadeShift", -1.0)
	else:
		material.set_shader_parameter(&"_ShadeShift", cloth_shift)
	if not face_detail:
		# Os dois uniforms são source_color: escala em luz linear e volta para sRGB,
		# para o tom da borda não mudar com a intensidade.
		var rim := rim_color.srgb_to_linear() * rim_strength
		material.set_shader_parameter(&"_RimColor", Color(rim.r, rim.g, rim.b, 1.0).linear_to_srgb())
		material.set_shader_parameter(&"_RimFresnelPower", rim_power)
		material.set_shader_parameter(&"_RimLift", rim_lift)
		material.set_shader_parameter(&"_RimLightingMix", rim_lighting_mix)
	if hair:
		material.set_shader_parameter(&"_SphereAdd", painted_texture(TEXTURES + "hair_matcap.png"))
		material.set_shader_parameter(&"_MatcapColor",
				Color(hair_shine, hair_shine, hair_shine, 1.0).linear_to_srgb())

	var outline := material.next_pass as ShaderMaterial
	if outline:
		outline.set_shader_parameter(&"_OutlineWidth", hair_outline_cm if hair else outline_cm)
		outline.set_shader_parameter(&"_OutlineColor", outline_color)
		# Cor fixa: o traço não clareia nem escurece com a luz.
		outline.set_shader_parameter(&"_OutlineColorMode", 0.0)
		outline.set_shader_parameter(&"_OutlineLightingMix", 0.0)
