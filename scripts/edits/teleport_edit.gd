class_name TeleportEdit
extends RealityEdit

# Teleporte: os inimigos atingidos há pouco (ou os mais próximos) são recortados de onde
# estão e colados longe, no alto, na direção em que o herói olha.


func execute(caster: PlayerController) -> void:
	for target: PlaneLock in caster.reality_targets():
		caster.teleport_target(target.get_parent() as Node3D)
