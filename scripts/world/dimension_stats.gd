class_name DimensionStats
extends Resource

@export_group("Estalo")
@export var shift_cooldown: float = 0.25
@export var hitstop_duration: float = 0.06
@export_range(0.0, 1.0) var hitstop_scale: float = 0.05
@export var flash_duration: float = 0.12
@export_range(0.0, 1.0) var flash_alpha: float = 0.6

@export_group("Câmera lateral")
@export var ortho_size: float = 11.0
@export var camera_distance_2d: float = 30.0
@export var camera_pitch_2d_degrees: float = -8.0
@export var foreground_clip: float = 1.2
@export var camera_height_2d: float = 1.6
@export var camera_lead_2d: float = 1.5
@export var follow_speed_2d: float = 10.0

@export_group("Estilos de realidade")
@export var style_set: StyleSet
