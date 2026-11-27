class_name RealityStyle
extends Resource

@export var id: StringName
@export var display_name: String
@export var silhouette_mode: bool = false
@export var shader: Shader
@export var parameters: Dictionary[StringName, Variant] = {}
@export var tint_flash: Color = Color.WHITE
## Página de quadrinho (tarefa 019): cor do papel e do nanquim da moldura nesta dimensão.
@export var page_paper: Color = Color(0.96, 0.93, 0.84)
@export var page_ink: Color = Color(0.05, 0.04, 0.07)
