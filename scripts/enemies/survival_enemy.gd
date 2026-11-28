class_name SurvivalEnemy
extends Resource

# Um tipo de inimigo que os rounds de sobrevivência podem sortear (tarefa 024).

@export var scene: PackedScene
## Quanto gasta do orçamento do round.
@export var cost: int = 1
## Primeiro round em que pode aparecer.
@export var first_round: int = 1
## Chance relativa de ser sorteado.
@export var weight: float = 1.0
