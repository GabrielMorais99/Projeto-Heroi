class_name SurvivalDistrict
extends Resource

# Um lugar da cidade onde um round de sobrevivência pode acontecer (tarefa 024).

@export var title: String = ""
## Centro do lugar, em coordenadas do mundo.
@export var anchor: Vector3 = Vector3.ZERO
## O herói "chegou" quando está a até esta distância (m) do centro.
@export var radius: float = 14.0
## Lugar dos rounds de chefe.
@export var boss_arena: bool = false
