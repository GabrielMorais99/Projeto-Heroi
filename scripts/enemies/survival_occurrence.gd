class_name SurvivalOccurrence
extends Resource

# Uma ocorrência (tarefa 043): o "caso" que o plantão anuncia para um round de
# sobrevivência. Dá manchete ao round e puxa o sorteio para um tipo de inimigo.

## Manchete do plantão; "%s" vira o nome do lugar.
@export var headline: String = ""
## Linha de apoio, embaixo da manchete.
@export var caption: String = ""
## Primeiro round em que pode ser sorteada.
@export var first_round: int = 1
## Chance relativa de ser sorteada.
@export var weight: float = 1.0
## Só para round de chefe (true) ou só para round comum (false).
@export var boss: bool = false
## Inimigo que esta ocorrência traz em maior número, e por quanto o peso dele é multiplicado.
@export var favored: PackedScene
@export var favor: float = 3.0
## Lugares em que pode acontecer (títulos dos distritos); vazio = qualquer um.
@export var districts: PackedStringArray = []


func title_for(place: String) -> String:
	return headline % place if headline.contains("%s") else headline


func fits(number: int, boss_round: bool, place: String) -> bool:
	if boss != boss_round or number < first_round:
		return false
	return districts.is_empty() or districts.has(place)
