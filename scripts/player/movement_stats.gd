class_name MovementStats
extends Resource

@export_group("Locomoção")
## Corrida e caminhada com o direcional cheio, em m/s.
@export var move_speed: float = 8.0
@export var walk_speed: float = 1.6
## A corrida liga sozinha depois de `run_after` s com o direcional apertado, só com ele
## inclinado ao menos `run_min_input` (no analógico, meio caminho continua andando).
@export var run_after: float = 0.5
@export_range(0.0, 1.0) var run_min_input: float = 0.9
## Acelerações (m/s²): parado até a caminhada, e da caminhada à corrida (alivia no topo).
@export var walk_acceleration: float = 12.0
@export var run_acceleration: float = 22.0
@export var run_top_acceleration: float = 10.0
## Freios (m/s²) na faixa da caminhada e na da corrida.
@export var walk_brake: float = 16.0
@export var run_brake: float = 50.0
## Freio extra (m/s²) em curva acima de `curve_angle` graus, correndo.
@export var curve_brake: float = 10.0
@export var curve_angle: float = 60.0
## Giro máximo da direção da velocidade (rad/s), andando e correndo.
@export var walk_turn_rate: float = 12.0
@export var run_turn_rate: float = 6.0
## Reversão: direcional a mais de `pivot_angle` graus da velocidade. Sem pivô, a velocidade
## troca de lado na hora e o corpo vira a `reverse_face_rate` rad/s.
@export var pivot_angle: float = 135.0
@export var reverse_face_rate: float = 60.0
## Pivô (desligado): acima de `pivot_min_speed` m/s freia a `pivot_brake` m/s² até
## `pivot_exit_speed` m/s, com o corpo virando a `pivot_face_rate` rad/s.
@export var pivot_enabled: bool = false
@export var pivot_min_speed: float = 5.0
@export var pivot_brake: float = 50.0
@export var pivot_exit_speed: float = 0.9
@export var pivot_face_rate: float = 25.0
## Pivô desfeito: o direcional voltou para menos de tantos graus da velocidade antiga.
@export var pivot_cancel_angle: float = 90.0
## Giro do corpo (rad/s) fora do pivô.
@export var standing_face_rate: float = 15.0
## Abaixo desta velocidade (m/s) a direção vai direto para o direcional.
@export var steer_start_speed: float = 0.3
## Acima desta velocidade (m/s) o corpo aponta para a velocidade, não para o direcional.
@export var face_velocity_speed: float = 0.5
## No ar sem correr, o direcional leva a esta velocidade (m/s): o pulo andando avança.
@export var air_walk_speed: float = 4.0
## Modo Desenho: aceleração e freio antigos (vetoriais).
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

@export_group("Golpe")
@export var attack_aim_cone: float = 60.0
@export var attack_aim_cone_idle: float = 80.0
@export var attack_aim_behind_range: float = 2.0
@export var attack_aim_height: float = 1.6
@export var attack_min_gap: float = 1.1
@export var attack_turn_time: float = 0.07
@export var attack_brake: float = 40.0
