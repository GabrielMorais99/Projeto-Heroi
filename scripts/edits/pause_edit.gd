class_name PauseEdit
extends RealityEdit

# Pausa: congela inimigos próximos; golpes acumulam knockback e "estouram" no fim.

@export var radius: float = 10.0
@export var duration: float = 1.2


func execute(caster: PlayerController) -> void:
	for target in targets_in_radius(caster, radius):
		target.freeze(duration)
