class_name BossStats
extends EnemyStats

@export var phase_thresholds: PackedFloat32Array = [0.66, 0.33]
@export var phase_speed_multiplier: PackedFloat32Array = [1.0, 1.15, 1.35]
@export var poise_per_phase: PackedFloat32Array = [30.0, 30.0, 0.0]
@export var launchable_from_phase: int = 3
@export var pull_cooldown: float = 8.0
@export var pull_warning: float = 1.0

@export var cuts: Array[AttackData] = []
@export var rush: AttackData
@export var rush_distance: float = 10.0
@export var projectile: ProjectileData
