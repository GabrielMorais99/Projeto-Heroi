class_name AttackData
extends Resource

@export var id: StringName

@export_group("Fases (frames a 60 fps)")
@export_range(0, 120, 1, "or_greater") var startup_frames: int
@export_range(1, 120, 1, "or_greater") var active_frames: int = 1
@export_range(0, 120, 1, "or_greater") var recovery_frames: int

@export_group("Impacto")
## O golpe acerta alvos de qualquer camada.
@export var cuts_dimensions: bool = false
@export var damage: float
@export var hitstun_frames: int
@export var hitstop_frames: int = 0
@export var screen_shake: float = 0.0
## X aponta para a direita do atacante, Y para cima e Z para a frente.
@export var knockback: Vector3
@export var hitbox_size: Vector3 = Vector3.ONE
## Usa os mesmos eixos do knockback, a partir dos pés do atacante.
@export var hitbox_offset: Vector3

@export_group("Ímã")
@export var magnet_range: float = 4.0
@export var magnet_max_speed: float = 18.0

@export_group("Movimento")
@export var lunge_speed: float
@export_range(0.0, 1.0) var move_multiplier: float = 0.0
@export var air_hang: bool
@export var downward_speed: float

@export_group("Cancelamento")
@export var cancel_frame: int
@export var next_light: AttackData
@export var next_heavy: AttackData
