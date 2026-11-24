class_name MovementStats
extends Resource

@export_group("Locomoção")
@export var move_speed: float = 8.0
@export var ground_acceleration: float = 80.0
@export var ground_deceleration: float = 100.0
@export var air_acceleration: float = 32.0
@export var air_deceleration: float = 12.0
@export var turn_speed: float = 20.0

@export_group("Pulo")
@export var jump_speed: float = 11.0
@export var gravity: float = 28.0
@export var fall_gravity_multiplier: float = 1.6
@export_range(0.0, 1.0) var jump_cut_multiplier: float = 0.45
@export var coyote_time: float = 0.10
@export var jump_buffer_time: float = 0.10
@export_range(0, 10, 1, "or_greater") var air_jumps: int = 1

@export_group("Dash")
@export var dash_speed: float = 24.0
@export var dash_duration: float = 0.18
@export var dash_cooldown: float = 0.35

@export_group("Câmera")
@export var follow_speed: float = 18.0
@export var camera_height: float = 1.35
@export var camera_distance: float = 5.5
@export var mouse_sensitivity: float = 0.0025
@export var stick_speed: float = 2.8
@export var initial_pitch_degrees: float = -14.0
@export var min_pitch_degrees: float = -65.0
@export var max_pitch_degrees: float = 45.0
@export var normal_fov: float = 70.0
@export var dash_fov: float = 78.0
@export var fov_blend_time: float = 0.10
