class_name SurvivalData
extends Resource

# Regras do modo de sobrevivência (tarefa 024): rounds sem fim, cada um num lugar da cidade.

@export var title: String = "TRANSMISSÃO AO VIVO"
## O primeiro da lista é o lugar do round 1.
@export var districts: Array[SurvivalDistrict] = []
@export var enemies: Array[SurvivalEnemy] = []
## Casos que o plantão anuncia; sem nenhum, o round é só "round N".
@export var occurrences: Array[SurvivalOccurrence] = []
@export var boss_scene: PackedScene
## Um round de chefe a cada tantos rounds; 0 = nunca.
@export var boss_every: int = 5

@export_group("Orçamento")
## Orçamento do round N = base + por_round * N.
@export var base_budget: int = 4
@export var budget_per_round: int = 2
## No round de chefe, a escolta usa esta fração do orçamento.
@export var boss_escort: float = 0.5
## Vivos ao mesmo tempo no round N = base + por_round * N, até o teto.
@export var alive_base: float = 4.0
@export var alive_per_round: float = 0.5
@export var alive_cap: int = 9
## Quantos nascem por vez e de quanto em quanto tempo (s).
@export var squad_size: int = 3
@export var squad_interval: float = 2.5

@export_group("Onde nascem")
## Distância (m) do herói em que os inimigos nascem.
@export var spawn_min: float = 8.0
@export var spawn_max: float = 13.0
## Inimigo que ficar além desta distância (m) por `leash_time` s é trazido para perto.
@export var leash: float = 40.0
@export var leash_time: float = 5.0

@export_group("Ritmo")
## Aviso antes do round 1 (s).
@export var warning_time: float = 4.0
## Intervalo entre rounds (s).
@export var break_time: float = 12.0
## Depois do intervalo, tempo (s) para chegar ao lugar antes de a Produção vir até o herói.
@export var travel_time: float = 25.0
## Fração da vida recuperada no intervalo por nota de estilo (D = 1 ... SSS = 7).
@export var heal_per_grade: float = 0.1
