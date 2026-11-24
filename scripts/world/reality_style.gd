class_name RealityStyle
extends Resource

@export var id: StringName
@export var display_name: String
@export var silhouette_mode: bool = false
@export var shader: Shader
@export var parameters: Dictionary[StringName, Variant] = {}
@export var tint_flash: Color = Color.WHITE
