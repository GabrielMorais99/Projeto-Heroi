class_name EncounterWave
extends Resource

# Uma leva de um encontro (tarefa 016): quem nasce, onde e o que o letreiro anuncia.

## Texto do aviso quando a leva começa.
@export var announce: String = ""
## Cena do inimigo; vazia = a do próprio diretor.
@export var enemy_scene: PackedScene
## Um inimigo por ponto (coordenadas do diretor). Vazio = a formação posta à mão na cena.
@export var spawn_points: PackedVector3Array = PackedVector3Array()
