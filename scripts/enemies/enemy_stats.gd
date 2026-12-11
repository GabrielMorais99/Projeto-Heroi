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

@export_group("Variedade (tarefa 038)")
## Jogadas sorteadas a cada ataque, sem repetir a anterior. Vazio = `attack` e `combo`.
@export var patterns: Array[EnemyPattern] = []
## O tempo do aviso varia esta fração para mais ou para menos.
@export_range(0.0, 0.9) var windup_jitter: float = 0.0
## O intervalo entre ataques varia esta fração para mais ou para menos.
@export_range(0.0, 0.9) var cooldown_jitter: float = 0.0
## Chance de o aviso ser falso: no meio dele o inimigo dá um passo de lado e
## ataca de novo com o aviso curto `feint_windup`.
@export_range(0.0, 1.0) var feint_chance: float = 0.0
@export var feint_step_speed: float = 5.0
@export var feint_step_time: float = 0.22
@export var feint_windup: float = 0.2
## Chance de parar a sequência depois de cada golpe.
@export_range(0.0, 1.0) var combo_cut_chance: float = 0.0
## Chance de recuar num salto curto quando o herói começa um golpe a até `evade_range`.
@export_range(0.0, 1.0) var evade_chance: float = 0.0
@export var evade_range: float = 3.0
@export var evade_speed: float = 9.0
@export var evade_time: float = 0.18
## Intervalo sorteado (s) para trocar o lado em que rodeia. Zero = sempre o mesmo lado.
@export var circle_flip_interval: Vector2 = Vector2.ZERO

@export_group("")
@export var gravity: float = 28.0
@export var knockdown_threshold_y: float = 8.0
@export var getup_time: float = 0.6
## Velocidade mínima contra a parede (m/s). Zero desativa o cartaz.
@export var wall_splat_speed: float = 6.5
@export var poster_duration: float = 8.0
## Impulso para cima (Y) e para fora da parede (Z) ao levar um golpe.
@export var peel_launch: Vector3 = Vector3(0, 8, 3)

@export_group("Reação (tarefa 057)")
## Permite cambaleio, derrubada horizontal e reinício do tempo deitado.
@export var full_reactions: bool = true
@export var hit_friction: float = 20.0
@export var air_drag: float = 1.5
@export var stagger_speed: float = 5.0
@export var knockdown_speed: float = 8.5
@export var stagger_time: float = 0.45
@export var knockdown_lift: float = 3.5
@export var getup_duration: float = 0.9
@export var turn_rate: float = 12.0
@export var face_attacker_time: float = 0.1
@export var corpse_time: float = 0.8

@export_group("Erro e corpo (tarefa 058)")
@export var whiff_lunge_speed: float = 3.5
@export var whiff_friction: float = 8.0
@export var whiff_stagger_time: float = 0.8
@export var whiff_stumble_time: float = 0.4
@export var body_hit_min_speed: float = 5.0
@export var body_hit_radius: float = 0.8
@export var body_hit_height: float = 1.2
@export var body_hit_damage: float = 5.0
@export var body_hit_transfer: float = 0.6
@export var body_hit_min_transfer_speed: float = 4.0
@export var body_hit_keep: float = 0.7
@export var body_hit_stun: float = 0.3
@export var body_hit_shake: float = 0.12
@export var body_hit_shake_time: float = 0.15
