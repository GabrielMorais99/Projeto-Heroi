class_name TeleportEdit
extends RealityEdit

@export var max_targets: int = 3
@export var aim_seconds: float = 2.5
@export var aim_range: float = 18.0
@export var drop_height: float = 2.5
@export var spacing: float = 1.0
@export var ground_stun: float = 0.6
@export var impact_damage: float = 10.0
@export var impact_stun: float = 0.8
@export var wall_height: float = 1.6
@export var wall_duration: float = 1.5


func available(target: EditTarget) -> bool:
	if not is_instance_valid(target) or not target.is_valid_target():
		return false
	var enemy := target.body as EnemyGrunt
	return not enemy or not enemy.health.is_dead()


func _targets(caster: PlayerController) -> Array[EditTarget]:
	var found: Array[EditTarget] = []
	for plane in caster.reality_targets():
		var target := plane.get_parent().get_node_or_null(^"EditTarget") as EditTarget
		if available(target):
			found.append(target)
			if found.size() == max_targets:
				break
	return found


func can_execute(caster: PlayerController) -> bool:
	return caster.paste_aim == null and not caster.selecting_dimension and not caster.is_invulnerable \
			and not _targets(caster).is_empty()


func execute(caster: PlayerController) -> void:
	var targets := _targets(caster)
	if targets.is_empty() or caster.paste_aim != null:
		return
	caster.cancel_attack()
	var aim := PasteAim.new()
	caster.paste_aim = aim
	caster.add_child(aim)
	aim.start(caster, self, targets)


func begin_cast(caster: PlayerController, applied: Callable) -> void:
	execute(caster)
	if caster.paste_aim != null:
		caster.paste_aim.applied.connect(applied.bind(cooldown), CONNECT_ONE_SHOT)
