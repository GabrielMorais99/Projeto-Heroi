class_name EnemyPattern
extends Resource

# Uma jogada de inimigo (tarefa 038): o golpe de abertura, o que ele emenda e
# como avisa. O EnemyStats lista várias e o inimigo sorteia uma a cada ataque,
# para a luta não ser sempre a mesma.

@export var attack: AttackData
## Golpes emendados depois de `attack` enquanto o herói estiver ao alcance.
@export var combo: Array[AttackData] = []
## Tempo do aviso (s); zero usa o do EnemyStats.
@export var windup_time: float = 0.0
## Distância (m) em que a jogada começa; zero usa o alcance do EnemyStats.
@export var reach: float = 0.0
## Chance relativa de ser sorteada.
@export var weight: float = 1.0
