class_name TrustRules
extends Resource

@export_group("Teto de poder")
@export_range(0.0, 100.0) var start_value: float = 50.0
## Teto da Confiança. O herói deste jogo não tem teto: os dados usam um valor enorme.
@export var max_value: float = 100.0
## Piso da Confiança: ela nunca cai abaixo disto (o herói deste jogo fica sempre no topo).
@export var min_value: float = 0.0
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
@export var boss_defeat_bonus: float = 15.0
@export var launched_defeat_bonus: float = 2.0
@export var damage_penalty_multiplier: float = 0.6

@export_group("Dimensão")
@export var dimension_cancel_bonus: float = 5.0
@export_range(1, 20, 1, "or_greater") var style_min_combo: int = 3
@export var style_bonus: float = 2.0
@export var shift_cost_idle: float = 2.0

@export_group("Presciência")
@export_range(0, 4) var prescience_min_tier: int = 1
@export var prescience_cost: float = 3.0
@export var prescience_invulnerability: float = 0.3
@export var prescience_step: float = 1.6
@export var perfect_dodge_window: float = 0.15
@export var perfect_dodge_bonus: float = 4.0
@export var counter_window: float = 0.5
@export var counter_damage_multiplier: float = 1.25

@export_group("Edições")
@export var edit_in_combo_bonus: float = 2.0

@export_group("Inatividade")
@export var idle_delay: float = 6.0
@export var idle_decay_per_second: float = 1.0
@export_range(0.0, 100.0) var idle_floor: float = 20.0
