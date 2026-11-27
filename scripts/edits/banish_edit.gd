class_name BanishEdit
extends RealityEdit

# Outra dimensão: joga os inimigos atingidos há pouco (ou os mais próximos) numa dimensão
# onde o herói não está; lá eles ficam congelados como desenho no chão ou na parede. Usar
# de novo perto de exilados traz todos de volta, soltos no ar para o combo.


func execute(caster: PlayerController) -> void:
	var exiled := caster.exiled_in_reach()
	if not exiled.is_empty():
		for target: PlaneLock in exiled:
			caster.recall_target(target)
		return
	for target: PlaneLock in caster.reality_targets():
		caster.banish_target(target)
