extends SceneTree
## Locomoção com peso (tarefas 054 e 055): anda de mãos nos bolsos e passa a correr sozinho
## segurando o direcional (Shift é só o dash, que emenda na corrida), curva e parada com
## peso, virada na hora (sem pivô), passada que não patina (pose final, lida em
## skeleton_updated), mistura sincronizada sem o idle, inclinação do HeroLean só correndo,
## molas do VRM e reversão no 2D. O deslocamento lê o direcional por consulta, então
## Input.action_press basta (apertado logo depois de physics_frame, o dash vê o "acabou
## de apertar" no mesmo passo). Tudo num piso de teste longe da cidade, sem inimigos.

const PAD_Y := 300.0
const START := Vector3(0.0, PAD_Y + 0.05, 0.0)
const ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"dash", &"jump"]
const TOES: Array[StringName] = [&"LeftToes", &"RightToes"]
const FEET: Array[StringName] = [&"LeftFoot", &"RightFoot", &"LeftToes", &"RightToes"]

var _failed: bool = false
var _hero: CharacterBody3D
var _visual: Node
var _lean: Node
var _skeleton: Skeleton3D
var _dimension: Node
## Escala do esqueleto (m no mundo por unidade) e folga do chão (m, no mundo).
var _units: float = 1.0
var _clearance: float = 0.02
## Caminhada da tarefa (m/s) e o tempo até a corrida ligar sozinha (s), lidos do Resource.
var _walk: float = 1.6
var _run_after: float = 0.5
## Passada: escorregamento do dedo apoiado (velocidade dele / do corpo), quadro a quadro.
var _measuring: bool = false
var _slips: Array[float] = []
var _last_toes: Dictionary[StringName, Vector3] = {}
## Pés no chão: altura do pé mais baixo acima do chão (m), a menor vista desde o reset.
var _watch_feet: bool = false
var _lowest_foot: float = INF


func _check(ok: bool, description: String) -> void:
	print("%s | %s" % ["OK" if ok else "FALHOU", description])
	if not ok:
		_failed = true


func _initialize() -> void:
	_run.call_deferred()


func _ticks(seconds: float) -> int:
	return roundi(seconds * Engine.physics_ticks_per_second)


func _wait(seconds: float) -> void:
	for tick in _ticks(seconds):
		await physics_frame


func _speed() -> float:
	return Vector2(_hero.velocity.x, _hero.velocity.z).length()


func _flat_velocity() -> Vector3:
	return Vector3(_hero.velocity.x, 0.0, _hero.velocity.z)


func _release_all() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func _press(actions: Array[StringName]) -> void:
	for action in actions:
		Input.action_press(action)


func _pockets() -> Array:
	return (_visual.get(&"_pockets") as Array).map(func(pose: SkeletonModifier3D) -> float: return pose.influence)


## Põe o herói parado no piso e espera assentar.
func _place(where: Vector3 = START) -> void:
	await physics_frame
	_release_all()
	_hero.velocity = Vector3.ZERO
	_hero.global_position = where
	_hero.reset_physics_interpolation()
	await _wait(0.8)


## Segura a caminhada: com `on`, a corrida não liga sozinha (para medir a caminhada).
func _keep_walking(on: bool) -> void:
	(_hero.get(&"stats") as Resource).set(&"run_after", 999.0 if on else _run_after)


## Corre em linha reta (dash com a frente, que emenda na corrida) por `seconds`.
func _sprint(seconds: float) -> void:
	await physics_frame
	_press([&"move_forward", &"dash"])
	await _wait(seconds)


func _median(values: Array[float]) -> float:
	if values.is_empty():
		return INF
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


func _on_skeleton_updated() -> void:
	if _watch_feet:
		var lowest := INF
		for bone_name in FEET:
			var bone := _skeleton.find_bone(bone_name)
			lowest = minf(lowest, (_skeleton.get_bone_global_pose(bone).origin.y
					- _skeleton.get_bone_global_rest(bone).origin.y) * _units)
		_lowest_foot = minf(_lowest_foot, lowest)
	if not _measuring:
		_last_toes.clear()
		return
	# Velocidade do dedo no mundo = a do corpo + a do dedo em relação ao corpo (a animação).
	var delta := _hero.get_process_delta_time()
	var body := _flat_velocity()
	var best_height := INF
	var best_slip := -1.0
	for bone_name in TOES:
		var bone := _skeleton.find_bone(bone_name)
		var pose := _skeleton.get_bone_global_pose(bone)
		var relative := _skeleton.global_transform * pose.origin - _hero.global_position
		var height := (pose.origin.y - _skeleton.get_bone_global_rest(bone).origin.y) * _units - _clearance
		if _last_toes.has(bone_name) and delta > 0.0 and body.length() > 0.1:
			var toe := body + (relative - _last_toes[bone_name]) / delta
			toe.y = 0.0
			if height < best_height:
				best_height = height
				best_slip = toe.length() / body.length()
		_last_toes[bone_name] = relative
	if best_slip >= 0.0 and best_height <= 0.025:
		_slips.append(best_slip)


func _run() -> void:
	var arena := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	for i: int in 4:
		await physics_frame
	_dimension = root.get_node(^"Dimension")
	_hero = arena.get_node(^"Player") as CharacterBody3D
	_visual = _hero.get_node(^"Visual/Model/Hero")
	_skeleton = _hero.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_lean = _skeleton.get_node_or_null(^"HeroLean")
	_units = absf(_skeleton.global_basis.get_scale().y)
	var lock := _skeleton.get_node_or_null(^"RootLock")
	if lock:
		_clearance = float(lock.get(&"ground_clearance"))
	var stats: Resource = _hero.get(&"stats")
	_walk = float(stats.get(&"walk_speed"))
	_run_after = float(stats.get(&"run_after"))
	_skeleton.skeleton_updated.connect(_on_skeleton_updated)
	# Sem inimigos: um golpe ou um desvio trocaria a animação no meio da medição.
	for node: Node in arena.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if node.is_in_group(&"enemies") or (script and script.get_global_name() == &"EnemySpawner"):
			node.process_mode = Node.PROCESS_MODE_DISABLED
	for enemy: Node in get_nodes_in_group(&"enemies"):
		enemy.get_parent().remove_child(enemy)
		enemy.queue_free()
	# Piso largo e livre, longe da cidade; câmera virada para −z (frente = −z).
	var pad := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	shape.shape = box
	pad.add_child(shape)
	arena.add_child(pad)
	pad.global_position = Vector3(0.0, PAD_Y - 0.5, 0.0)
	(_hero.get_node(^"CameraRig") as Node3D).rotation.y = 0.0

	_check_structure(lock)
	_check_springs()
	await _check_walk()
	await _check_run()
	await _check_curve()
	await _check_reversal()
	await _check_stop()
	await _check_lean()
	await _check_landing()
	await _check_review_fixes()
	await _check_2d()
	_release_all()
	quit(1 if _failed else 0)


## Critérios 7 (mistura) e a ordem dos modificadores.
func _check_structure(lock: Node) -> void:
	var tree := _visual.get(&"_tree") as AnimationTree
	var root_node := tree.tree_root as AnimationNodeBlendTree
	var loco := root_node.get_node(&"loco") as AnimationNodeBlendSpace1D
	var idle_name: StringName = _visual.get(&"idle_animation")
	var points: Array[String] = []
	var has_idle := false
	for i in loco.get_blend_point_count():
		var clip := loco.get_blend_point_node(i) as AnimationNodeAnimation
		points.append("%s@%.2f" % [clip.animation, loco.get_blend_point_position(i)])
		has_idle = has_idle or clip.animation == idle_name
	_check(loco.sync_mode == AnimationNodeBlendSpace1D.SYNC_MODE_CYCLIC_MUTABLE,
			"a mistura da locomoção usa SYNC_MODE_CYCLIC_MUTABLE")
	_check(not has_idle and points == ["p/Walk_Formal@1.07", "p/Jog_Fwd@5.90", "p/Sprint@8.30"],
			"a mistura tem só caminhada, trote e corrida nas velocidades naturais, sem o idle (%s)" % ", ".join(points))
	var idle := root_node.get_node(&"idle") as AnimationNodeAnimation
	var ground := root_node.get_node(&"ground") as AnimationNodeTransition
	_check(idle and idle.animation == idle_name and ground and ground.get_input_count() == 2
			and absf(ground.xfade_time - 0.15) < 0.051,
			"o idle fica fora, numa troca idle/andando de %.2f s" % (ground.xfade_time if ground else -1.0))
	var order: Array[String] = []
	for child: Node in _skeleton.get_children():
		if child is SkeletonModifier3D:
			order.append(String(child.name))
	var lean_at := order.find("HeroLean")
	_check(lock != null and _lean != null and lean_at == order.find("RootLock") + 1
			and lean_at < order.find("PocketRight") and lean_at < order.find("SnapPose"),
			"o HeroLean fica logo depois do RootLock e antes das poses de mão (%s)" % ", ".join(order))


## Critério 9: as molas do paletó e do cabelo ganharam gravidade na simulação em uso.
func _check_springs() -> void:
	var secondary: Node = null
	for node: Node in _hero.find_children("*", "", true, false):
		var script := node.get_script() as Script
		if script and script.resource_path.ends_with("vrm_secondary.gd"):
			secondary = node
	_check(secondary != null, "o modelo tem o VRMSecondary")
	if not secondary:
		return
	var coat: Array[float] = []
	var coat_drag: Array[float] = []
	var hair: Array[float] = []
	for state: RefCounted in secondary.get(&"spring_bones_internal"):
		var spring: Resource = state.get(&"springbone")
		var joints := ",".join(spring.get(&"joint_nodes") as PackedStringArray)
		var gravity := spring.get(&"gravity_power") as PackedFloat64Array
		var drag := spring.get(&"drag_force") as PackedFloat64Array
		var effective := (1.0 if gravity.is_empty() else gravity[0]) * float(spring.get(&"gravity_scale")) \
				* float(state.get(&"gravity_multiplier"))
		if joints.contains("CoatSkirt"):
			coat.append(effective)
			coat_drag.append((1.0 if drag.is_empty() else drag[0]) * float(spring.get(&"drag_force_scale")))
		elif joints.contains("HairJoint"):
			hair.append(effective)
	_check(coat.size() == 18 and coat.all(func(g: float) -> bool: return g > 0.0)
			and coat_drag.all(func(d: float) -> bool: return d > 0.0),
			"as %d cadeias do paletó na simulação têm gravidade %.2f e resistência %.2f (antes 0 e 0)"
			% [coat.size(), coat.max() if coat else 0.0, coat_drag.max() if coat_drag else 0.0])
	_check(hair.size() == 7 and hair.all(func(g: float) -> bool: return g > 0.0),
			"as %d cadeias do cabelo têm gravidade %.2f" % [hair.size(), hair.max() if hair else 0.0])


## Critérios 1 e 6 (andando): caminhada com o direcional cheio, mãos nos bolsos, pé sem patinar.
func _check_walk() -> void:
	await _place()
	_keep_walking(true)
	var standing_roll := absf(float(_lean.get(&"roll")))
	_check(_visual.get(&"_ground_state") == &"idle", "parado, o herói está no idle (fora da mistura)")
	_check(rad_to_deg(standing_roll) < 0.5, "parado, a inclinação fica abaixo de 0,5° (%.2f°)" % rad_to_deg(standing_roll))
	_press([&"move_forward"])
	var reached := INF
	for tick in _ticks(1.0):
		await physics_frame
		if reached == INF and _speed() >= _walk * 0.95:
			reached = float(tick + 1) / Engine.physics_ticks_per_second
	_slips.clear()
	_measuring = true
	var total := 0.0
	var samples := 0
	for tick in _ticks(2.0):
		await physics_frame
		total += _speed()
		samples += 1
	_measuring = false
	var average := total / samples
	var pockets := _pockets()
	_check(absf(average - _walk) <= _walk * 0.05,
			"andando: a velocidade estabiliza em %.2f m/s (%.1f ±5%%), alcançada em %.2f s" % [average, _walk, reached])
	_check(pockets.all(func(p: float) -> bool: return p >= 0.7),
			"andando: mãos nos bolsos (influência %s, mínimo 0,7)" % str(pockets))
	_check(_visual.get(&"_ground_state") == &"loco" and not _hero.call(&"is_running"),
			"andando: na mistura da locomoção, sem correr")
	var slip := _median(_slips)
	_check(_slips.size() >= 20 and slip < 0.3,
			"andando a %.1f m/s: o dedo apoiado escorrega a %d%% da velocidade do corpo (mediana de %d quadros, máximo 30%%)"
			% [_walk, roundi(slip * 100.0), _slips.size()])
	_keep_walking(false)
	await physics_frame
	_release_all()
	# Andando em zigue-zague: a inclinação de curva é só da corrida (andando dava trancos de 10°).
	await _place()
	_keep_walking(true)
	var zig_roll := 0.0
	for turn in 6:
		await physics_frame
		_release_all()
		_press([&"move_forward", &"move_left" if turn % 2 == 0 else &"move_right"])
		for tick in _ticks(0.3):
			await physics_frame
			zig_roll = maxf(zig_roll, absf(float(_lean.get(&"roll"))))
	_check(rad_to_deg(zig_roll) < 1.0, "andando em zigue-zague, o corpo não deita (%.2f°, até 1°)" % rad_to_deg(zig_roll))
	_keep_walking(false)
	await physics_frame
	_release_all()
	# Corrida sozinha: segurando o direcional, anda até run_after e depois corre.
	await _place()
	await physics_frame
	_press([&"move_forward"])
	await _wait(_run_after - 0.05)
	var early_run: bool = _hero.call(&"is_running")
	var early_speed := _speed()
	await _wait(0.1)
	var on_time: bool = _hero.call(&"is_running")
	await _wait(0.9)
	_check(not early_run and early_speed <= _walk * 1.05 and on_time and _speed() >= 7.6,
			"segurando o direcional ele anda (%.2f m/s), passa a correr em %.2f s (±0,05) e chega a %.2f m/s, sem Shift"
			% [early_speed, _run_after, _speed()])
	await physics_frame
	_release_all()
	# Analógico: na metade ele só anda, e o tempo da corrida conta só com o direcional cheio.
	await _place()
	await physics_frame
	Input.action_press(&"move_forward", 0.5)
	await _wait(1.0)
	var half_run: bool = _hero.call(&"is_running")
	var half_speed := _speed()
	Input.action_press(&"move_forward", 1.0)
	await _wait(0.1)
	var full_early: bool = _hero.call(&"is_running")
	await _wait(_run_after + 0.1)
	var full_late: bool = _hero.call(&"is_running")
	Input.action_press(&"move_forward", 0.5)
	await _wait(0.05)
	var back_half: bool = _hero.call(&"is_running")
	_check(not half_run and half_speed <= _walk * 0.6 and not full_early and full_late and not back_half,
			"analógico: na metade anda a %.2f m/s sem correr; cheio, a corrida espera o tempo dela; de volta à metade, para de correr"
			% half_speed)
	await physics_frame
	_release_all()
	# Toque em Shift com a frente: o dash emenda na corrida, sem segurar nada.
	await _place()
	await physics_frame
	_press([&"move_forward"])
	await _wait(0.1)
	await physics_frame
	Input.action_press(&"dash")
	await physics_frame
	await physics_frame
	Input.action_release(&"dash")
	await _wait(float((_hero.get(&"stats") as Resource).get(&"dash_duration")) + 0.1)
	_check(_hero.call(&"is_running") and _speed() >= 7.6,
			"um toque em Shift com a frente emenda o dash na corrida (%.2f m/s logo depois)" % _speed())
	await physics_frame
	_release_all()


## Critérios 2 e 6 (correndo): o dash com a frente emenda na corrida a 8 m/s, sem bolsos; soltar
## Shift não muda nada (ele é só o dash).
func _check_run() -> void:
	await _place()
	await _sprint(0.6)
	_slips.clear()
	_measuring = true
	var low := INF
	var high := 0.0
	for tick in _ticks(1.2):
		await physics_frame
		low = minf(low, _speed())
		high = maxf(high, _speed())
	_measuring = false
	var pockets := _pockets()
	_check(low >= 8.0 * 0.95 and high <= 8.0 * 1.05 and _hero.call(&"is_running"),
			"correndo: depois do dash com a frente fica entre %.2f e %.2f m/s (8 ±5%%)" % [low, high])
	_check(pockets.all(func(p: float) -> bool: return p <= 0.1),
			"correndo: mãos fora dos bolsos (influência %s, máximo 0,1)" % str(pockets))
	var slip := _median(_slips)
	_check(_slips.size() >= 15 and slip < 0.3,
			"correndo a 8 m/s: o dedo apoiado escorrega a %d%% da velocidade do corpo (mediana de %d quadros, máximo 30%%)"
			% [roundi(slip * 100.0), _slips.size()])
	await physics_frame
	Input.action_release(&"dash")
	var slowest := INF
	for tick in _ticks(0.6):
		await physics_frame
		slowest = minf(slowest, _speed())
	_check(slowest >= 7.6 and _hero.call(&"is_running"),
			"soltar Shift não para a corrida (mínimo %.2f m/s depois de soltar)" % slowest)
	await physics_frame
	_release_all()


## Critério 3: curva de 90° correndo, sem passar por zero.
func _check_curve() -> void:
	await _place()
	await _sprint(1.2)
	await physics_frame
	Input.action_release(&"move_forward")
	Input.action_press(&"move_right")
	var wanted := Vector3.RIGHT
	var low := INF
	var turned := INF
	for tick in _ticks(0.8):
		await physics_frame
		low = minf(low, _speed())
		if turned == INF and _flat_velocity().angle_to(wanted) < deg_to_rad(3.0):
			turned = float(tick + 1) / Engine.physics_ticks_per_second
	_check(low >= 8.0 * 0.7, "curva de 90° correndo: a velocidade não cai abaixo de %.2f m/s (mínimo 5,6)" % low)
	_check(turned <= 0.5, "curva de 90°: a velocidade aponta para o lado novo em %.2f s (até 0,5 s)" % turned)
	await physics_frame
	_release_all()


## Critério 4 (tarefa 055): reversão correndo vira na hora, sem pivô.
func _check_reversal() -> void:
	await _place()
	await _sprint(1.2)
	await physics_frame
	Input.action_release(&"move_forward")
	Input.action_press(&"move_back")
	var wanted := Vector3.BACK
	var pivoted := false
	var facing := INF
	var flipped := INF
	var slowest := INF
	for tick in _ticks(0.6):
		await physics_frame
		var time := float(tick + 1) / Engine.physics_ticks_per_second
		pivoted = pivoted or _hero.call(&"is_pivoting")
		var face: Vector3 = _hero.get(&"facing_direction")
		if facing == INF and face.dot(wanted) >= 0.97:
			facing = time
		if flipped == INF and _flat_velocity().dot(wanted) >= 7.0:
			flipped = time
		slowest = minf(slowest, _speed())
	_check(not pivoted and flipped <= 0.03 and slowest >= 7.0,
			"reversão correndo vira na hora, sem pivô: no lado novo em %.3f s, sem frear (mínimo %.2f m/s)" % [flipped, slowest])
	_check(facing <= 0.1, "na virada o corpo aponta para o lado novo em %.2f s (até 0,1 s)" % facing)
	await physics_frame
	_release_all()


## Critério 5: parada correndo.
func _check_stop() -> void:
	await _place()
	await _sprint(1.2)
	await physics_frame
	_release_all()
	var stopped := INF
	for tick in _ticks(0.8):
		await physics_frame
		if stopped == INF and _speed() < 0.01:
			stopped = float(tick + 1) / Engine.physics_ticks_per_second
	_check(stopped >= 0.2 and stopped <= 0.4, "parada correndo chega a zero em %.2f s (entre 0,2 e 0,4 s)" % stopped)


## Gira o direcional em volta (3 rad/s) correndo, por `seconds`; devolve o maior roll (rad).
func _circle(seconds: float, from_angle: float = 0.0) -> float:
	var biggest := 0.0
	for tick in _ticks(seconds):
		await physics_frame
		var angle := from_angle + 3.0 * float(tick) / Engine.physics_ticks_per_second
		var x := -sin(angle)
		var y := -cos(angle)
		_set_strength(&"move_right", x)
		_set_strength(&"move_left", -x)
		_set_strength(&"move_back", y)
		_set_strength(&"move_forward", -y)
		biggest = maxf(biggest, absf(float(_lean.get(&"roll"))))
	return biggest


func _set_strength(action: StringName, strength: float) -> void:
	if strength > 0.01:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


## Critério 8: inclinação em círculo, parado e no Modo Desenho e no 2D (zero).
func _check_lean() -> void:
	await _place()
	await _sprint(0.8)
	_lowest_foot = INF
	_watch_feet = true
	var roll := await _circle(2.0)
	_watch_feet = false
	var side := 1.0 if float(_lean.get(&"roll")) > 0.0 else -1.0
	_check(rad_to_deg(roll) > 4.0, "correndo em círculo, o corpo deita %.1f° para dentro (mínimo 4°)" % rad_to_deg(roll))
	_check(side > 0.0, "girando para a esquerda, ele deita para a esquerda (para dentro da curva)")
	_check(_lowest_foot >= _clearance - 0.006,
			"deitado na curva, o pé mais baixo fica a %.3f m do chão de repouso (mínimo %.3f): nada afunda" % [_lowest_foot, _clearance - 0.006])
	# Modo Desenho no meio do círculo: a inclinação vai a zero.
	_hero.call(&"_set_paper", true)
	await _circle(1.0, 6.0)
	var paper_roll := absf(float(_lean.get(&"roll")))
	_check(paper_roll == 0.0 and float(_lean.get(&"pitch")) == 0.0,
			"no Modo Desenho a inclinação vai a zero (%.3f°)" % rad_to_deg(paper_roll))
	_hero.call(&"_set_paper", false)
	await physics_frame
	_release_all()
	await _wait(1.5)
	var standing := absf(float(_lean.get(&"roll")))
	_check(rad_to_deg(standing) < 0.5, "parado depois da curva, a inclinação fica em %.2f° (até 0,5°)" % rad_to_deg(standing))


## Pouso: parado, clipe curto conforme a queda; andando, o quadril afunda e volta na mola
## sem os pés entrarem no chão.
func _check_landing() -> void:
	await _place()
	await physics_frame
	_press([&"jump"])
	var landed := false
	for tick in _ticks(2.0):
		await physics_frame
		if tick > 5 and _hero.is_on_floor():
			landed = true
			break
	await process_frame
	var action: StringName = _visual.get(&"_action_name")
	var hold := float(_visual.get(&"_action_left"))
	_check(landed and action == _visual.get(&"land_animation") and hold > 0.15 and hold <= 0.35,
			"pouso parado: clipe de pouso por %.2f s (de 0,18 a 0,35 s, queda a %.1f m/s)"
			% [hold, float(_hero.get(&"landing_speed"))])
	await physics_frame
	_release_all()
	await _wait(1.0)
	# Andando: pula e segura a frente; no pouso o afundo cresce e volta.
	_keep_walking(true)
	await physics_frame
	_press([&"move_forward"])
	await _wait(0.6)
	await physics_frame
	_press([&"jump"])
	landed = false
	for tick in _ticks(2.0):
		await physics_frame
		if tick > 5 and _hero.is_on_floor():
			landed = true
			break
	# Arma a medida dos pés já no passo do pouso, antes da primeira pose depois dele.
	_lowest_foot = INF
	_watch_feet = true
	var deepest := 0.0
	var settled := INF
	var after := 0.0
	while after < 0.6:
		await process_frame
		after += _hero.get_process_delta_time()
		var dip := float(_lean.get(&"dip"))
		deepest = maxf(deepest, dip)
		# Desde o pouso: a subida do RootLock ficou no ar e os joelhos seguram o pé no afundo.
		_watch_feet = true
		if settled == INF and deepest > 0.0 and dip < 0.01:
			settled = after
	_watch_feet = false
	_check(landed and deepest >= 0.055 and deepest <= 0.105,
			"pouso andando: o quadril afunda %.3f m (de 0,06 a 0,10, queda a %.1f m/s)" % [deepest, float(_hero.get(&"landing_speed"))])
	_check(settled <= 0.4, "o afundo volta em %.2f s (mola de cerca de 0,25 s)" % settled)
	_check(_lowest_foot >= _clearance - 0.006,
			"desde o pouso andando, os joelhos dobram e o pé mais baixo fica a %.3f m do chão (mínimo %.3f)" % [_lowest_foot, _clearance - 0.006])
	_keep_walking(false)
	await physics_frame
	_release_all()


## Achados das revisões: pulinho andando com afundo, pulo andando que avança, empurrão de
## golpe sem virar o corpo e embalo do dash no ar.
func _check_review_fixes() -> void:
	# Pulinho andando (toque no pulo): o pulo ainda se desfaz no pouso e o afundo vem mesmo assim.
	await _place()
	_keep_walking(true)
	await physics_frame
	_press([&"move_forward"])
	await _wait(0.6)
	await physics_frame
	_press([&"jump"])
	await physics_frame
	await physics_frame
	Input.action_release(&"jump")
	var landed := false
	for tick in _ticks(2.0):
		await physics_frame
		if tick > 3 and _hero.is_on_floor():
			landed = true
			break
	var deepest := 0.0
	var after := 0.0
	while after < 0.3:
		await process_frame
		after += _hero.get_process_delta_time()
		deepest = maxf(deepest, float(_lean.get(&"dip")))
	_check(landed and deepest >= 0.04,
			"pulinho andando: o quadril afunda %.3f m no pouso (mínimo 0,04; queda a %.1f m/s)"
			% [deepest, float(_hero.get(&"landing_speed"))])
	await physics_frame
	_release_all()

	# Pulo andando (inteiro): no ar o direcional leva à velocidade de pulo, não à da caminhada.
	await _place()
	await physics_frame
	_press([&"move_forward"])
	await _wait(0.3)
	await physics_frame
	_press([&"jump"])
	var air_walk := float((_hero.get(&"stats") as Resource).get(&"air_walk_speed"))
	var fastest := 0.0
	for tick in _ticks(1.5):
		await physics_frame
		if tick > 3 and _hero.is_on_floor():
			break
		fastest = maxf(fastest, _speed())
	_check(fastest >= air_walk * 0.9,
			"pulo andando avança: no ar ele chega a %.2f m/s (mínimo %.1f)" % [fastest, air_walk * 0.9])
	_keep_walking(false)
	await physics_frame
	_release_all()

	# Fim do empurrão de um golpe recebido, sem direcional: o corpo não vira para o escorregão.
	await _place()
	await physics_frame
	_press([&"move_forward"])
	await _wait(0.3)
	await physics_frame
	_release_all()
	await _wait(0.4)
	var facing_before: Vector3 = _hero.get(&"facing_direction")
	_hero.velocity = Vector3(0.0, 0.0, 6.0)
	_hero.set(&"_hitstun_left", 0.2)
	await _wait(0.8)
	var facing_after: Vector3 = _hero.get(&"facing_direction")
	_check(facing_after.dot(facing_before) > 0.97,
			"depois do empurrão de um golpe, sem direcional, ele continua olhando para a frente (%.2f)"
			% facing_after.dot(facing_before))

	# Dash no ar com toque em Shift e a frente apertada: o embalo cai no ritmo do ar.
	await _place()
	await physics_frame
	_press([&"jump"])
	await _wait(0.1)
	await physics_frame
	_press([&"move_forward", &"dash"])
	await physics_frame
	await physics_frame
	Input.action_release(&"dash")
	var dash_time := float(_hero.get(&"stats").get(&"dash_duration"))
	await _wait(dash_time + 0.1)
	var air_speed := _speed()
	var airborne := not _hero.is_on_floor()
	_check(airborne and air_speed >= 5.0,
			"dash no ar com a frente apertada: 0,1 s depois ele ainda vai a %.2f m/s no ar (mínimo 5)" % air_speed)
	await physics_frame
	_release_all()

	# Virada e pulo no mesmo passo: o giro rápido continua no ar.
	await _place()
	await _sprint(1.2)
	await physics_frame
	Input.action_release(&"move_forward")
	_press([&"move_back", &"jump"])
	var turned := INF
	for tick in _ticks(0.3):
		await physics_frame
		var face: Vector3 = _hero.get(&"facing_direction")
		if turned == INF and face.dot(Vector3.BACK) >= 0.97:
			turned = float(tick + 1) / Engine.physics_ticks_per_second
	_check(turned <= 0.1, "virando e pulando juntos, o corpo aponta para o lado novo em %.2f s (até 0,1 s)" % turned)
	await physics_frame
	_release_all()
	await _wait(1.0)


## Critério 10 e o zero do 2D: anda só no eixo do plano, vira na hora, sem inclinação.
func _check_2d() -> void:
	await _place()
	_keep_walking(true)
	_dimension.set(&"plane_axis", Vector3.RIGHT)
	_dimension.set(&"plane_origin", _hero.global_position)
	_dimension.call(&"force_layer", 1)
	await _wait(0.3)
	var line_z := _hero.global_position.z
	await physics_frame
	_press([&"move_right", &"move_forward"])
	var off_plane := 0.0
	var biggest_roll := 0.0
	for tick in _ticks(1.0):
		await physics_frame
		off_plane = maxf(off_plane, maxf(absf(_hero.velocity.z), absf(_hero.global_position.z - line_z)))
		biggest_roll = maxf(biggest_roll, absf(float(_lean.get(&"roll"))))
	_check(off_plane < 0.001 and absf(_speed() - _walk) < _walk * 0.05,
			"no 2D ele anda só no eixo do plano a %.2f m/s (fora do eixo: %.4f)" % [_speed(), off_plane])
	_keep_walking(false)
	await physics_frame
	_press([&"dash"])
	for tick in _ticks(0.8):
		await physics_frame
		biggest_roll = maxf(biggest_roll, absf(float(_lean.get(&"roll"))))
	var running := _hero.velocity.x
	await physics_frame
	Input.action_release(&"move_right")
	Input.action_press(&"move_left")
	var pivoted := false
	var turned := INF
	var slowest := INF
	for tick in _ticks(0.6):
		await physics_frame
		pivoted = pivoted or _hero.call(&"is_pivoting")
		var face: Vector3 = _hero.get(&"facing_direction")
		if turned == INF and face.dot(Vector3.LEFT) > 0.99:
			turned = float(tick + 1) / Engine.physics_ticks_per_second
		off_plane = maxf(off_plane, maxf(absf(_hero.velocity.z), absf(_hero.global_position.z - line_z)))
		biggest_roll = maxf(biggest_roll, absf(float(_lean.get(&"roll"))))
		if tick > 0:
			slowest = minf(slowest, -_hero.velocity.x)
	_check(running > 7.6 and not pivoted and turned <= 0.1 and slowest > 7.0 and off_plane < 0.001,
			"no 2D a reversão correndo (%.1f m/s) vira na hora: corpo em %.2f s, do outro lado sem frear (mínimo %.2f m/s)"
			% [running, turned, slowest])
	_check(biggest_roll == 0.0, "no 2D a inclinação fica em zero (%.3f°)" % rad_to_deg(biggest_roll))
	await physics_frame
	_release_all()
	_dimension.call(&"force_layer", 0)
	await _wait(0.3)
