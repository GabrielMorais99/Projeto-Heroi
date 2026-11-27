class_name BlinkEdit
extends RealityEdit

@export var stun_duration: float = 0.4
@export var invulnerability: float = 0.2


func can_execute(caster: PlayerController) -> bool:
	var target := caster.aimed_enemy()
	return target != null and caster.blink_destination(target).is_finite()


func execute(caster: PlayerController) -> void:
	var target := caster.aimed_enemy() as EnemyGrunt
	if target and caster.blink_behind(target):
		target.stun(stun_duration)
		caster.protect_after_blink(invulnerability)
