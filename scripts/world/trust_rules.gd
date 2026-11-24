class_name TrustRules
extends Resource

@export_group("Teto de poder")
@export_range(0.0, 100.0) var start_value: float = 50.0
@export var tier_thresholds: PackedFloat32Array = [0.0, 25.0, 50.0, 75.0, 100.0]
@export var damage_by_tier: PackedFloat32Array = [0.8, 0.9, 1.0, 1.15, 1.3]

@export_group("Combate")
@export_range(0, 20, 1, "or_greater") var recent_hit_count: int = 3
@export var variety_bonus: float = 1.5
@export var repeat_penalty: float = 0.5
@export_range(1, 20, 1, "or_greater") var combo_step: int = 5
@export_range(0.01, 10.0, 0.01, "or_greater") var combo_timeout: float = 1.2
@export var combo_bonus: float = 3.0
@export var defeat_bonus: float = 4.0
@export var launched_defeat_bonus: float = 2.0
@export var damage_penalty_multiplier: float = 0.6

@export_group("Dimensão")
@export var dimension_cancel_bonus: float = 5.0
@export_range(1, 20, 1, "or_greater") var style_min_combo: int = 3
@export var style_bonus: float = 2.0
@export var shift_cost_idle: float = 2.0

@export_group("Inatividade")
@export var idle_delay: float = 6.0
@export var idle_decay_per_second: float = 1.0
@export_range(0.0, 100.0) var idle_floor: float = 20.0
