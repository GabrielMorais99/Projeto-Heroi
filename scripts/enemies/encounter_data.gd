class_name EncounterData
extends Resource

# Encontro com começo e fim (tarefa 016): levas em ordem e, no fim, o quadro com a nota.

@export var title: String = "TRANSMISSÃO AO VIVO"
@export var waves: Array[EncounterWave] = []
## Pausa (s) entre o último inimigo de uma leva cair e a próxima nascer.
@export var next_wave_delay: float = 2.0
