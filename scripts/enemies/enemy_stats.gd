class_name EnemyStats
extends Resource

@export var max_health: float = 40.0
@export var move_speed: float = 4.5
@export var acceleration: float = 30.0
@export var aggro_range: float = 14.0
@export var attack_range: float = 1.8
@export var preferred_distance: float = 2.5
@export var windup_time: float = 0.45
@export var attack: AttackData
## Golpes emendados depois de `attack` enquanto o herói estiver a até `combo_reach`.
@export var combo: Array[AttackData] = []
@export var combo_reach: float = 2.6
## Velocidade (m/s) com que rodeia o herói enquanto espera a vez; 0 = fica parado.
@export var circle_speed: float = 0.0
@export var attack_cooldown: float = 1.4
@export var gravity: float = 28.0
@export var knockdown_threshold_y: float = 8.0
@export var getup_time: float = 0.6
## Velocidade mínima contra a parede (m/s). Zero desativa o cartaz.
@export var wall_splat_speed: float = 6.5
@export var poster_duration: float = 8.0
## Impulso para cima (Y) e para fora da parede (Z) ao levar um golpe.
@export var peel_launch: Vector3 = Vector3(0, 8, 3)
