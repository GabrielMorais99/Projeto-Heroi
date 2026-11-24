class_name EnemySpawner
extends Node3D

@export var enemy_scene: PackedScene
var _formation: Array[Transform3D] = []
var _living: int = 0


func _enter_tree() -> void:
	if not _formation.is_empty():
		return
	# Guarda a formação antes que os filhos sejam projetados no plano 2D.
	for child: Node in get_children():
		if child is EnemyGrunt:
			_formation.append(child.transform)
			_track(child)


func _track(enemy: EnemyGrunt) -> void:
	_living += 1
	enemy.died.connect(_on_enemy_died, CONNECT_ONE_SHOT)


func _on_enemy_died() -> void:
	_living -= 1
	if _living > 0:
		return
	await get_tree().create_timer(3.0).timeout
	for spawn: Transform3D in _formation:
		var enemy := enemy_scene.instantiate() as EnemyGrunt
		enemy.transform = spawn
		_track(enemy)
		add_child(enemy)
