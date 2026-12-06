class_name CharacterSurfaceStyle
extends Resource

# Como pintar uma superfície do corpo de um vilão (tarefas 015 e 017). Vale para as
# superfícies cujo "malha/material" contém `match` ("Hoodie", "Ch08_hair",
# "Head_Geo"...). Vira parâmetros do shaders/toon_character.gdshader.

@export var match: String = ""
@export var hidden: bool = false
## Separa pele de tecido pela cor da textura: `skin_tint` na pele, `color` no resto.
@export var skin_split: bool = false
@export var skin_tint: Color = Color.WHITE
@export var color: Color = Color.WHITE
## Sem `skin_split`: esta superfície é pele e recebe o tom de pele sorteado do indivíduo.
@export var toned: bool = false
## 0 = textura × cor; 1 = tinge (brilho da textura × `gain` × cor).
@export_range(0.0, 1.0) var recolor: float = 0.0
@export var gain: float = 1.0
@export var alpha_cut: float = 0.5
## Quanto a textura vira desenho chapado; negativo = usa o padrão do modelo.
@export_range(-1.0, 1.0) var flatten: float = -1.0
@export var outline: bool = true
@export var unlit: bool = false
## Retângulo de UV pintado de `mask_color` (bandana, tapa-olho). Tamanho zero = nenhum.
@export var mask: Rect2 = Rect2()
@export var mask_color: Color = Color.BLACK
