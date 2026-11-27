class_name InvertEdit
extends RealityEdit

# Antigravidade: todos os inimigos num raio grande em volta do herói (em qualquer
# direção) sobem devagar e ficam flutuando a `float_height` por `duration` segundos,
# prontos para o combo aéreo; ao acabar, despencam e tomam dano de queda.

@export var reach: float = 12.0
@export var float_height: float = 2.6
## Força da subida (fração da gravidade, invertida): baixa = sobe devagar e flutua.
@export var lift: float = 0.45
@export var duration: float = 4.0
@export var fall_damage: float = 8.0


func execute(caster: PlayerController) -> void:
	for target in targets_in_radius(caster, reach):
		target.invert(duration, fall_damage, float_height, lift)
