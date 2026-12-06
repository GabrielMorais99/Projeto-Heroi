extends SceneTree

const LIGHT_ATTACK: AttackData = preload("res://data/combat/light_1.tres")
const HEAVY_ATTACK: AttackData = preload("res://data/combat/heavy_1.tres")
const TOON := preload("res://shaders/toon.gdshader")
const SPARKLE := preload("res://shaders/flash_sparkle.gdshader")

# Sem tipos DroneSwarm/PlayerController aqui: o script de teste compila antes dos
# autoloads, e o PlayerController usa o Trust.
var _failed: bool = false
var _swarm: Node3D
var _drones: Array[CameraDrone] = []


func _initialize() -> void:
	create_timer(30.0, true, false, true).timeout.connect(_timeout)
	_run.call_deferred()


func _timeout() -> void:
	Engine.time_scale = 1.0
	_check(false, "o teste dos drones excedeu 30 s")
	quit(1)


func _check(condition: bool, label: String) -> void:
	print("%s | %s" % ["OK" if condition else "FALHOU", label])
	_failed = _failed or not condition


func _run() -> void:
	var arena := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(arena)
	current_scene = arena
	var player := arena.get_node("Player")
	_swarm = arena.get_node_or_null("DroneSwarm") as Node3D
	_check(_swarm != null, "a Arena tem um enxame de drones")
	if _swarm == null:
		quit(1)
		return
	for node: Node in _swarm.get_children():
		if node is CameraDrone:
			_drones.append(node)
	_check(_drones.size() == 3, "a Arena tem três drones-câmera")
	for drone: CameraDrone in _drones:
		_check(_uses_scenery_toon(drone), "%s usa o toon de cenário" % drone.name)
	_check(_flash_count() == 0, "flashes invisíveis em repouso")

	await create_timer(2.0, false, true).timeout
	await physics_frame
	var focus: Vector3 = _swarm.get("_focus")
	var away := focus - root.get_camera_3d().global_position
	away.y = 0.0
	for drone: CameraDrone in _drones:
		var offset := drone.global_position - focus
		var distance := Vector2(offset.x, offset.z).length()
		_check(distance >= _swarm.get(&"radius_min") - 1.0 and distance <= _swarm.get(&"radius_max") + 1.0,
				"%s tem raio de %.2f m" % [drone.name, distance])
		_check(offset.y >= _swarm.get(&"height_min") - 1.0 and offset.y <= _swarm.get(&"height_max") + 1.0,
				"%s tem altura de %.2f m" % [drone.name, offset.y])
		_check(offset.dot(away) > 0.0 and drone.visible, "%s está ao fundo" % drone.name)
		var probe := PhysicsPointQueryParameters3D.new()
		probe.position = drone.global_position
		probe.collision_mask = _swarm.get(&"collision_mask")
		var hits := drone.get_world_3d().direct_space_state.intersect_point(probe)
		_check(hits.is_empty(), "%s está fora dos sólidos" % drone.name)

	await _check_flashes(player)
	await _check_burst(player)
	await _check_wall()
	quit(1 if _failed else 0)


func _check_flashes(player: Node) -> void:
	Engine.time_scale = 0.0
	player.attack_hit.emit(LIGHT_ATTACK, null)
	var deadline := Time.get_ticks_usec() + 100_000
	var fired := false
	while Time.get_ticks_usec() < deadline:
		await process_frame
		fired = fired or _flash_count() > 0
	_check(not fired, "golpe leve passa sem flash")

	player.attack_hit.emit(HEAVY_ATTACK, null)
	deadline = Time.get_ticks_usec() + 100_000
	while _flash_count() == 0 and Time.get_ticks_usec() < deadline:
		await process_frame
	var visible_flashes := _flash_count()
	_check(visible_flashes >= 1 and visible_flashes <= 2,
			"golpe forte dispara flash em até 0,1 s com o tempo do jogo parado")
	await create_timer(0.5, true, false, true).timeout
	_check(_flash_count() == 0, "luzes e brilhos voltam a ficar invisíveis")
	Engine.time_scale = 1.0


# Golpe em grupo: o attack_hit sai uma vez por alvo no mesmo quadro, mas a rajada é uma só.
func _check_burst(player: Node) -> void:
	Engine.time_scale = 0.0
	for i: int in range(3):
		player.attack_hit.emit(HEAVY_ATTACK, null)
	var most := 0
	var deadline := Time.get_ticks_usec() + 260_000
	while Time.get_ticks_usec() < deadline:
		await process_frame
		most = maxi(most, _flash_count())
	_check(most >= 1 and most <= 2, "três acertos fortes no mesmo quadro dão uma rajada só (%d flashes)" % most)
	await create_timer(0.3, true, false, true).timeout
	Engine.time_scale = 1.0


# Parede logo atrás da luta, alta demais para passar por cima: os drones não caem na
# cara do herói nem entram nela; somem e voltam quando o espaço reabre.
func _check_wall() -> void:
	# Foco só no herói, para a parede ficar onde o teste quer mesmo com inimigos chegando.
	_swarm.set(&"focus_radius", 0.0)
	await create_timer(1.5, false, true).timeout
	var focus: Vector3 = _swarm.get("_focus")
	var away := focus - root.get_camera_3d().global_position
	away.y = 0.0
	away = away.normalized()
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 60.0, 1.0)
	shape.shape = box
	wall.add_child(shape)
	current_scene.add_child(wall)
	wall.global_transform = Transform3D(Basis.looking_at(away), focus + away * 3.0 + Vector3.UP * 10.0)
	# Pode desviar para o lado da parede; o que não pode é ficar à vista perto do herói,
	# do lado da câmera ou dentro de um sólido.
	var near := 0.5 * float(_swarm.get(&"radius_min"))
	var behind := ""
	var deadline := Time.get_ticks_usec() + 2_500_000
	var settled := Time.get_ticks_usec() + 1_500_000
	var bad := ""
	while Time.get_ticks_usec() < deadline:
		await physics_frame
		if Time.get_ticks_usec() < settled:
			continue
		var live_focus: Vector3 = _swarm.get("_focus")
		var live_away := live_focus - root.get_camera_3d().global_position
		live_away.y = 0.0
		for drone: CameraDrone in _drones:
			var probe := PhysicsPointQueryParameters3D.new()
			probe.position = drone.global_position
			probe.collision_mask = _swarm.get(&"collision_mask")
			if not drone.get_world_3d().direct_space_state.intersect_point(probe).is_empty():
				bad = "%s entrou num sólido" % drone.name
			var offset := drone.global_position - live_focus
			# A face da parede fica a 2,5 m do foco; passar dela é atravessar o prédio.
			if (drone.global_position - focus).dot(away) > 2.5:
				behind = "%s ficou atrás da parede" % drone.name
			if not drone.visible:
				continue
			if Vector2(offset.x, offset.z).length() < near:
				bad = "%s à vista a %.2f m do foco" % [drone.name, Vector2(offset.x, offset.z).length()]
			elif offset.dot(live_away.normalized()) < -0.25:
				bad = "%s à vista do lado da câmera (%.2f m; câmera girou %.1f°)" % [drone.name,
						offset.dot(live_away.normalized()), rad_to_deg(live_away.angle_to(away))]
	_check(bad.is_empty(), "com parede atrás da luta, nenhum drone à vista colado no herói %s" % bad)
	_check(behind.is_empty(), "nenhum drone atravessa a parede %s" % behind)
	wall.queue_free()
	await create_timer(3.0, false, true).timeout
	for drone: CameraDrone in _drones:
		_check(drone.visible, "%s volta quando a parede sai" % drone.name)


func _uses_scenery_toon(drone: CameraDrone) -> bool:
	var meshes := drone.find_children("*", "MeshInstance3D", true, false)
	for node: Node in meshes:
		var part := node as MeshInstance3D
		var material := part.material_override as ShaderMaterial
		# O flash é a estrela somada à cena; o resto do drone é cenário toon.
		if part.name == &"FlashQuad":
			if material == null or material.shader != SPARKLE:
				return false
		elif material == null or material.shader != TOON or not material.get_shader_parameter(&"scenery"):
			return false
	return not meshes.is_empty()


func _flash_count() -> int:
	var count := 0
	for drone: CameraDrone in _drones:
		var light := drone.find_child("FlashLight", true, false) as OmniLight3D
		var quad := drone.find_child("FlashQuad", true, false) as MeshInstance3D
		if light != null and quad != null and (light.visible or quad.visible):
			count += 1
	return count
