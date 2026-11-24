class_name EchoEdit
extends RealityEdit

# Eco: o próximo golpe que acertar em até `window` segundos se repete `delay`
# segundos depois, no mesmo lugar, como um fantasma com parte do dano.

@export var window: float = 3.0
@export var delay: float = 0.35
@export var damage_ratio: float = 0.6


func execute(caster: PlayerController) -> void:
	caster.arm_echo(self)
