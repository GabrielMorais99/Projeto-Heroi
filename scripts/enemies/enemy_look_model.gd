class_name EnemyLookModel
extends Node3D

# Raiz de um modelo de inimigo (scenes/enemies/looks/*.tscn): guarda quais
# animações do AnimationPlayer do modelo o EnemyLook toca em cada situação.
# São dados do modelo, não lógica: trocar o modelo troca o jeito de lutar.

## Golpe (AttackData.id) -> animação.
@export var attack_animations: Dictionary[StringName, StringName] = {}
## Instante (s) do impacto em cada animação de golpe. Com ele o golpe toca em
## velocidade natural; sem ele a animação inteira é ajustada à duração do golpe.
@export var attack_impacts: Dictionary[StringName, float] = {}
## Limites da velocidade da preparação quando ela é ajustada ao tempo do golpe.
@export var windup_speed_min: float = 0.8
@export var windup_speed_max: float = 1.5
@export var default_attack: StringName = &"Punch_Cross"
@export var windup_animation: StringName = &"Punch_Enter"
@export var idle_animation: StringName = &"Idle_Loop"
@export var walk_animation: StringName = &"Walk_Loop"
@export var run_animation: StringName = &"Jog_Fwd_Loop"
@export var hit_blend: float = 0.05
@export var hit_animations: Array[StringName] = [&"Hit_Chest", &"Hit_Head"]
@export var launched_animation: StringName = &"Hit_Knockback"
@export var stagger_animation: StringName = &"Idle_Shield_Break"
@export var getup_animation: StringName = &"LayToIdle"
@export var death_speed: float = 1.3
@export var down_animation: StringName = &"Death01"
## Velocidade (m/s) em que cada ciclo foi animado, para os pés não patinarem.
@export var walk_reference_speed: float = 1.5
@export var run_reference_speed: float = 3.8
## Acima desta velocidade (m/s) o inimigo corre em vez de andar.
@export var run_threshold: float = 2.6
