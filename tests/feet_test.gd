extends SceneTree
## Pés no chão: na pose final (depois dos modificadores), nenhum osso do pé fica abaixo
## da própria altura de repouso mais a folga do HeroRootLock, parado, andando ou
## correndo, e o pé apoiado encosta no chão (não flutua). No ar a subida do quadril fica a do último apoio.

const BONES: Array[StringName] = [&"LeftFoot", &"RightFoot", &"LeftToes", &"RightToes"]
## Tolerância (m, espaço do esqueleto).
const SLACK := 0.004

var _failed: bool = false
var _skeleton: Skeleton3D
var _clearance: float
## Menor altura do pé mais baixo acima do repouso, por fase.
var _lowest: Dictionary[String, float] = {}
## Maior altura do pé mais baixo acima do repouso (o pé apoiado flutuando), por fase.
var _highest: Dictionary[String, float] = {}
## Quadros com um pé encostado no chão e quadros medidos, por fase.
var _contact: Dictionary[String, int] = {}
var _frames: Dictionary[String, int] = {}
var _phase: String = ""


func _check(ok: bool, description: String) -> void:
	print("%s | %s" % ["OK" if ok else "FALHOU", description])
	if not ok:
		_failed = true


func _initialize() -> void:
	_run.call_deferred()


func _on_skeleton_updated() -> void:
	if _phase.is_empty():
		return
	var lowest := INF
	for bone_name: StringName in BONES:
		var bone := _skeleton.find_bone(bone_name)
		lowest = minf(lowest, _skeleton.get_bone_global_pose(bone).origin.y
				- _skeleton.get_bone_global_rest(bone).origin.y)
	_lowest[_phase] = minf(_lowest.get(_phase, INF), lowest)
	_highest[_phase] = maxf(_highest.get(_phase, -INF), lowest)
	_frames[_phase] = _frames.get(_phase, 0) + 1
	if lowest <= _clearance + 0.015:
		_contact[_phase] = _contact.get(_phase, 0) + 1


func _drive(hero: CharacterBody3D, phase: String, seconds: float, speed: float) -> void:
	# Meio segundo para a mistura de animação assentar antes de medir.
	var ticks := roundi(seconds * Engine.physics_ticks_per_second)
	var settle := roundi(0.5 * Engine.physics_ticks_per_second)
	for tick: int in ticks + settle:
		if tick == settle:
			_phase = phase
		await physics_frame
		hero.velocity = Vector3(0.0, hero.velocity.y - 0.5, -speed)
		hero.move_and_slide()
	await process_frame
	_phase = ""


## Pulo: no ar a subida do quadril não muda (o quadril baixo vem da conversão e vale para
## todas as animações). Devolve a maior diferença, no ar, para a subida da saída do chão.
func _jump(hero: CharacterBody3D, lock: Node) -> float:
	var takeoff := float(lock.get(&"_lift"))
	hero.velocity = Vector3(0.0, 7.0, 0.0)
	var airborne := 0
	var worst := 0.0
	for tick: int in 60:
		await physics_frame
		hero.move_and_slide()
		hero.velocity.y -= 0.4
		if hero.is_on_floor():
			if airborne > 0:
				break
			continue
		airborne += 1
		worst = maxf(worst, absf(float(lock.get(&"_lift")) - takeoff))
	return worst if airborne > 10 and takeoff > 0.01 else INF


func _run() -> void:
	var arena := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	for i: int in 4:
		await physics_frame
	var hero := arena.get_node(^"Player") as CharacterBody3D
	_skeleton = hero.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var lock := _skeleton.get_node_or_null(^"RootLock")
	_check(lock != null, "o esqueleto do herói tem o RootLock")
	if not lock:
		quit(1)
		return
	_clearance = float(lock.get(&"ground_clearance")) / absf(_skeleton.global_basis.get_scale().y)
	_skeleton.skeleton_updated.connect(_on_skeleton_updated)
	hero.set_physics_process(false)
	hero.set_process_input(false)
	hero.set_process_unhandled_input(false)
	# Sem inimigos: um golpe trocaria a animação no meio da medição.
	for node: Node in arena.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if node.is_in_group(&"enemies") or (script and script.get_global_name() == &"EnemySpawner"):
			node.process_mode = Node.PROCESS_MODE_DISABLED
	for enemy: Node in get_nodes_in_group(&"enemies"):
		enemy.get_parent().remove_child(enemy)
		enemy.queue_free()
	# Corredor livre ao sul da praça (sem caixas da Arena no caminho).
	hero.global_position = Vector3(0.0, 0.05, 22.0)
	hero.reset_physics_interpolation()

	await _drive(hero, "parado", 1.5, 0.0)
	await _drive(hero, "andando", 2.0, 1.5)
	await _drive(hero, "correndo", 1.5, 8.0)
	await _drive(hero, "parado de novo", 1.0, 0.0)
	var air_lift := await _jump(hero, lock)

	for phase: String in ["parado", "andando", "correndo"]:
		var low: float = _lowest.get(phase, -1.0)
		_check(low >= _clearance - SLACK,
				"%s: o pé mais baixo fica a %.3f m do repouso (mínimo %.3f, a folga): nada afunda no chão" % [phase, low, _clearance])
	var standing: float = _highest.get("parado", 1.0)
	_check(standing <= _clearance + 0.01,
			"parado: o pé apoiado fica a %.3f m do repouso, encostado no chão (até %.3f)" % [standing, _clearance + 0.01])
	var walking: float = _lowest.get("andando", 1.0)
	_check(walking <= _clearance + 0.01,
			"andando: o pé apoiado encosta no chão (mais baixo a %.3f m do repouso)" % walking)
	var touching := float(_contact.get("andando", 0)) / maxf(float(_frames.get("andando", 0)), 1.0)
	_check(touching >= 0.6,
			"andando: um pé encosta no chão em %d%% dos quadros (mínimo 60%%), sem flutuar no meio da passada" % roundi(touching * 100.0))
	_check(air_lift <= 0.005,
			"no ar a subida do quadril fica a do último apoio (muda %.3f m): sem afundar na saída nem no pouso" % air_lift)
	quit(1 if _failed else 0)
