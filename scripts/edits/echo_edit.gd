class_name EchoEdit
extends RealityEdit

# Golpe Eco: o próximo golpe que acertar se repete `delay` segundos depois, no mesmo
# lugar, como um fantasma com parte do dano. Fica armado até acertar (window 0 = sem prazo).

@export var window: float = 0.0
@export var delay: float = 0.35
@export var damage_ratio: float = 0.6


func execute(caster: PlayerController) -> void:
	caster.arm_echo(self)
