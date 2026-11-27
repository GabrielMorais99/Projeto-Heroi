class_name SwapEdit
extends RealityEdit

@export var stun_duration: float = 0.5


func _destinations(caster: PlayerController, target: EnemyGrunt) -> PackedVector3Array:
	if not target:
		return PackedVector3Array()
	# Cada um cai no chão do ponto do outro (um alvo lançado não deixa o herói no ar).
	var hero_goal := TeleportSpace.floor_below(caster, target.global_position)
	var enemy_goal := TeleportSpace.floor_below(target, caster.global_position)
	var hero_spot := TeleportSpace.destination(caster, hero_goal, caster.global_position)
	var enemy_spot := TeleportSpace.destination(target, enemy_goal, target.global_position)
	if hero_spot.is_finite() and enemy_spot.is_finite():
		return PackedVector3Array([hero_spot, enemy_spot])
	return PackedVector3Array()


func can_execute(caster: PlayerController) -> bool:
	return not _destinations(caster, caster.aimed_enemy() as EnemyGrunt).is_empty()


func execute(caster: PlayerController) -> void:
	var target := caster.aimed_enemy() as EnemyGrunt
	var spots := _destinations(caster, target)
	if spots.is_empty():
		return
	caster.dashed.emit()
	TeleportSpace.move(target, spots[1])
	TeleportSpace.move(caster, spots[0])
	caster.face_target(target)
	caster.dash_ended.emit()
	target.stun(stun_duration)
