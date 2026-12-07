class_name BanishEdit
extends RealityEdit

# Exílio: joga todos os inimigos num raio grande numa dimensão onde o herói não
# está. Eles ficam congelados ali mesmo, no lugar e na pose em que estavam,
# visíveis só como fantasma. Usar de novo perto de exilados traz todos de volta, lançados
# no ar para o combo.


## Alcance (m): todos os inimigos da camada do herói até essa distância vão para o Exílio
## (o mesmo raio do Parar o Tempo). Trazer de volta usa o mesmo raio; se não houver ninguém
## perto para exilar, puxa de volta os exilados de qualquer lugar do mapa.
@export var reach: float = 14.0
## Distância (m) à frente do herói onde exilados trazidos de longe reaparecem.
@export var recall_distance: float = 4.0


func display_label(caster: PlayerController) -> String:
	if not caster.exiled_in_reach(reach).is_empty():
		return "Trazer de volta"
	if _banishable_in_reach(caster).is_empty() and not caster.exiled_in_reach(INF).is_empty():
		return "Puxar Exílio"
	return display_name


func execute(caster: PlayerController) -> void:
	var exiled := caster.exiled_in_reach(reach)
	if not exiled.is_empty():
		for target: PlaneLock in exiled:
			caster.recall_target(target)
		return
	var targets := _banishable_in_reach(caster)
	if not targets.is_empty():
		for lock: PlaneLock in targets:
			caster.banish_target(lock)
		return
	# Sem ninguém perto para exilar: puxa de volta os exilados de qualquer ponto da cidade
	# para perto do herói, evitando que um desenho esquecido segure o round.
	var distant := caster.exiled_in_reach(INF)
	for index: int in distant.size():
		var target := distant[index]
		_pull_near(caster, target, index, distant.size())
		caster.recall_target(target)


func _banishable_in_reach(caster: PlayerController) -> Array[PlaneLock]:
	var found: Array[PlaneLock] = []
	for enemy: Node in caster.get_tree().get_nodes_in_group(&"enemies"):
		var grunt := enemy as EnemyGrunt
		if grunt and grunt.health.is_dead():
			continue
		var lock := enemy.get_node_or_null(^"PlaneLock") as PlaneLock
		var body := enemy as Node3D
		if lock and body and lock.exilable and not lock.is_drawn() \
				and body.global_position.distance_to(caster.global_position) <= reach:
			found.append(lock)
	return found


func _pull_near(caster: PlayerController, target: PlaneLock, index: int, total: int) -> void:
	var body := target.get_parent() as CharacterBody3D
	if not body:
		return
	var goal: Vector3
	if Dimension.is_2d():
		var axis := Dimension.plane_axis
		var side := signf(caster.facing_direction.dot(axis))
		if side == 0.0:
			side = 1.0
		goal = Dimension.project_to_plane(caster.global_position + axis * (recall_distance + float(index) * 1.1) * side)
	else:
		var forward := caster.facing_direction
		forward.y = 0.0
		forward = forward.normalized() if not forward.is_zero_approx() else Vector3.FORWARD
		var spread := 0.0 if total <= 1 else lerpf(-0.65, 0.65, float(index) / float(total - 1))
		goal = caster.global_position + forward.rotated(Vector3.UP, spread) * recall_distance
	var spot := TeleportSpace.destination(body, goal, caster.global_position)
	if spot.is_finite():
		var grounded := TeleportSpace.floor_below(body, spot) + Vector3.UP * 0.05
		TeleportSpace.move(body, grounded)
