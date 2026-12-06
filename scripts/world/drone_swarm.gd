class_name DroneSwarm
extends Node3D

const FOCUS_HALF_LIFE: float = 0.4
## Folga da parede: o rotor fica a ~0,8 m do centro do drone.
const WALL_CLEARANCE: float = 1.2
const MAX_FLASH_DELAY_USEC: int = 80_000
## Golpe em grupo: o attack_hit sai uma vez por alvo, mas a rajada de flashes é uma só.
const BURST_WINDOW_USEC: int = 150_000
## Caminho bloqueado por mais tempo que isto: corte, o drone reaparece no lugar certo.
const STUCK_LIMIT: float = 1.0
## Desvios do ângulo (rad) tentados quando há parede logo atrás da luta.
const DETOURS: Array[float] = [0.0, 0.9, -0.9, 1.8, -1.8]

@export_range(0, 32) var count: int = 3
@export var radius_min: float = 7.0
@export var radius_max: float = 10.0
@export var height_min: float = 4.0
@export var height_max: float = 7.0
@export var orbit_speed: float = 0.25
@export var focus_radius: float = 14.0
@export_range(0.0, 89.0) var far_arc: float = 75.0
@export var heavy_shake: float = 0.10
@export_flags_3d_physics var collision_mask: int = 1

var _player: PlayerController
var _drones: Array[CameraDrone] = []
var _flash_queue: Dictionary[CameraDrone, int] = {}
var _paused_at: int
var _focus: Vector3
var _positioned: bool = false
var _orbit_time: float = 0.0
var _stuck: Dictionary[CameraDrone, float] = {}
var _last_burst: int = -BURST_WINDOW_USEC


func _ready() -> void:
	for i: int in range(count):
		var drone := CameraDrone.new()
		drone.name = "CameraDrone%d" % (i + 1)
		drone.hide()
		add_child(drone)
		_drones.append(drone)
	_player = get_tree().get_first_node_in_group(&"player") as PlayerController
	if _player != null:
		_player.attack_hit.connect(_on_attack_hit)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_player) or _drones.is_empty() or delta <= 0.0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return

	var hero := _player.global_position
	var center := Vector3.ZERO
	var nearby := 0
	var excluded: Array[RID] = [_player.get_rid()]
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy == null or enemy.is_queued_for_deletion():
			continue
		if enemy is CollisionObject3D:
			excluded.append((enemy as CollisionObject3D).get_rid())
		if hero.distance_squared_to(enemy.global_position) <= focus_radius * focus_radius:
			center += enemy.global_position
			nearby += 1

	var desired_focus := hero.lerp(center / nearby, 0.35) if nearby > 0 else hero
	var weight := 1.0 - pow(0.5, delta / FOCUS_HALF_LIFE)
	_focus = _focus.lerp(desired_focus, weight) if _positioned else desired_focus
	var away := _focus - camera.global_position
	# Na projeção ortográfica, o eixo da câmera coincide com a normal do plano.
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL or Vector2(away.x, away.z).is_zero_approx():
		away = -camera.global_basis.z
	away.y = 0.0
	away = away.normalized() if not away.is_zero_approx() else Vector3.FORWARD

	_orbit_time += delta * orbit_speed
	var arc := deg_to_rad(far_arc)
	var space := get_world_3d().direct_space_state
	var origin := _focus + Vector3.UP * 1.5
	# A lente mira o herói, puxada um pouco para os inimigos e abaixo do peito: na
	# transmissão do telão (tarefa 048) ele fica acima do meio do quadro, longe da tarja.
	var aim := hero.lerp(_focus, 0.4) + Vector3.UP * 0.6
	var ray := PhysicsRayQueryParameters3D.create(origin, origin, collision_mask, excluded)
	for i: int in range(_drones.size()):
		var fraction := (i + 0.5) / _drones.size()
		var phase := fraction * TAU
		var swing := arc / _drones.size()
		var direction := 1.0 if i % 2 == 0 else -1.0
		var angle := lerpf(-arc, arc, fraction) + swing * sin(_orbit_time * direction + phase)
		var radius := lerpf(radius_min, radius_max, 0.5 + 0.5 * sin(_orbit_time + phase))
		var height_wave := 0.5 - 0.5 * cos(_orbit_time + (fraction - 0.5) * PI)
		var height := lerpf(height_min, height_max, height_wave)
		# Parede logo atrás da luta: tenta outros ângulos (sem sair do arco do fundo,
		# senão ele fica ao lado do herói) e, por fim, subir. Sem espaço, o drone some
		# em vez de cair na cara do herói.
		var target := origin
		var reach := -1.0
		for attempt: int in DETOURS.size() + 1:
			var turn := clampf(angle + (DETOURS[attempt] if attempt < DETOURS.size() else 0.0), -arc, arc)
			var lift := height if attempt < DETOURS.size() else height_max + 4.0
			var wanted := _focus + away.rotated(Vector3.UP, turn) * radius + Vector3.UP * lift
			var cleared := _clear_target(space, ray, origin, wanted)
			var cleared_reach := Vector2(cleared.x - _focus.x, cleared.z - _focus.z).length()
			if cleared_reach > reach:
				target = cleared
				reach = cleared_reach
			if cleared.is_equal_approx(wanted):
				break
		var has_room := reach >= radius_min * 0.5

		var drone := _drones[i]
		if not _positioned:
			drone.global_position = target
			drone.reset_physics_interpolation()
		else:
			# A trajetória pode cruzar um prédio quando a câmera muda de lado: sobe por
			# cima dele e, se continuar preso, corta para o lugar certo.
			var path := _clear_target(space, ray, drone.global_position, target)
			if path.is_equal_approx(target):
				_stuck[drone] = 0.0
			else:
				var stuck: float = _stuck.get(drone, 0.0) + delta
				_stuck[drone] = stuck
				if stuck >= STUCK_LIMIT:
					drone.global_position = target
					drone.reset_physics_interpolation()
					_stuck[drone] = 0.0
				else:
					target = drone.global_position + Vector3.UP * 4.0
		drone.fly_to(target, aim, delta)
		var far_side_origin := hero if camera.projection == Camera3D.PROJECTION_ORTHOGONAL else _focus
		# Vale a posição de agora, não o destino: voltando de perto do herói, ele só
		# reaparece depois de se afastar.
		var offset := drone.global_position - _focus
		var at_distance := Vector2(offset.x, offset.z).length() >= radius_min * 0.5
		drone.visible = has_room and at_distance and (drone.global_position - far_side_origin).dot(away) > 0.0
	_positioned = true


func _clear_target(space: PhysicsDirectSpaceState3D, ray: PhysicsRayQueryParameters3D,
		from: Vector3, target: Vector3) -> Vector3:
	if from.is_equal_approx(target):
		return target
	ray.from = from
	ray.to = target
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return target
	var contact: Vector3 = hit.position
	return contact.move_toward(from, WALL_CLEARANCE)


func _on_attack_hit(attack: AttackData, _target: Hurtbox) -> void:
	if attack.screen_shake < heavy_shake:
		return
	var now := Time.get_ticks_usec()
	if now - _last_burst < BURST_WINDOW_USEC:
		return
	# Só drone à vista fotografa: o flash de um escondido sumiria junto com ele.
	var selected: Array[CameraDrone] = []
	selected.assign(_drones.filter(func(drone: CameraDrone) -> bool: return drone.visible))
	if selected.is_empty():
		return
	_last_burst = now
	selected.shuffle()
	for i: int in range(mini(randi_range(1, 2), selected.size())):
		var drone := selected[i]
		if not _flash_queue.has(drone):
			_flash_queue[drone] = now + randi_range(0, MAX_FLASH_DELAY_USEC)


func _process(_delta: float) -> void:
	if _flash_queue.is_empty():
		return
	var now := Time.get_ticks_usec()
	for drone: CameraDrone in _flash_queue.keys():
		if now >= _flash_queue[drone]:
			drone.flash()
			_flash_queue.erase(drone)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PAUSED:
			_paused_at = Time.get_ticks_usec()
		NOTIFICATION_UNPAUSED:
			var paused_usec := Time.get_ticks_usec() - _paused_at
			for drone: CameraDrone in _flash_queue:
				_flash_queue[drone] += paused_usec
