class_name BanishEdit
extends RealityEdit

# Outra dimensão: joga os inimigos atingidos há pouco (ou os mais próximos) numa dimensão
# onde o herói não está. Eles voltam sozinhos depois do tempo de arrasto.


func execute(caster: PlayerController) -> void:
	for target: PlaneLock in caster.reality_targets():
		caster.banish_target(target)
