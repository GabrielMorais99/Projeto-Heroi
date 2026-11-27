class_name BanishEdit
extends RealityEdit

# Dimensão Gap: joga todos os inimigos num raio grande numa dimensão onde o herói não
# está. Eles ficam congelados ali mesmo, no lugar e na pose em que estavam,
# visíveis só como fantasma. Usar de novo perto de exilados traz todos de volta, lançados
# no ar para o combo.


## Alcance (m): todos os inimigos da camada do herói até essa distância vão para a Gap
## (5× o alcance dos outros poderes). Trazer de volta usa o mesmo raio.
@export var reach: float = 25.0


func execute(caster: PlayerController) -> void:
	var exiled := caster.exiled_in_reach(reach)
	if not exiled.is_empty():
		for target: PlaneLock in exiled:
			caster.recall_target(target)
		return
	for enemy: Node in caster.get_tree().get_nodes_in_group(&"enemies"):
		var lock := enemy.get_node_or_null(^"PlaneLock") as PlaneLock
		var body := enemy as Node3D
		if lock and body and lock.draggable and lock.is_with_hero() 				and body.global_position.distance_to(caster.global_position) <= reach:
			caster.banish_target(lock)
