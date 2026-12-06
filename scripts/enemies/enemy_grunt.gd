class_name EnemyGrunt
extends CharacterBody3D

signal died
signal defeated(was_launched: bool)

## Modo treino (menu de pausa): ninguém persegue nem ataca o herói.
static var calm: bool = false

enum State { IDLE, CHASE, WINDUP, ATTACK, RECOVER, HITSTUN, LAUNCHED, KNOCKDOWN, DEAD }

const MAX_ATTACKERS: int = 2
const SEPARATION_RADIUS: float = 1.3
## Raio em volta do herói que nenhum inimigo invade (m).
const PERSONAL_SPACE: float = 1.0
const WALL_SLIDE_TIME: float = 0.4
const TRIP_MIN_SPEED: float = 1.0
const TRIP_IMPULSE_SPEED: float = 3.0
const SPLAT_COOLDOWN: float = 0.35
const POSTER_WALL_INSET: float = 0.04
## Distância máxima (m) entre a face da batida e a do muro na altura do peito.
const WALL_FACE_TOLERANCE: float = 0.15
static var _attackers: int = 0

@export var stats: EnemyStats
@export var windup_material: Material
@export var flash_material: Material
@export var immune_to_layer_effects: bool = false

@onready var health: Health = $Health
@onready var _plane: PlaneLock = $PlaneLock
@onready var _edit: EditTarget = $EditTarget
@onready var _attacks: AttackRunner = $AttackRunner
@onready var _hurtbox: Hurtbox = $Hurtbox
@onready var _hurtbox_collision: CollisionShape3D = $Hurtbox/CollisionShape3D
@onready var _hurtbox_capsule := _hurtbox_collision.shape as CapsuleShape3D
@onready var _hurtbox_height: float = _hurtbox_capsule.height
@onready var _hurtbox_position: Vector3 = _hurtbox_collision.position
@onready var _visual: Node3D = $Visual
@onready var _body: MeshInstance3D = $Visual/Model/Body
@onready var _poster_model: Node3D = $Visual/Model
@onready var _body_collider: CollisionShape3D = $CollisionShape3D

## Em caça (modo de sobrevivência): persegue o herói a qualquer distância.
var hunting: bool = false
var state: State = State.IDLE
var _player: PlayerController
var wall_pinned: bool:
	get:
		return _poster_left > 0.0
var _poster_left: float = 0.0
var _splat_cooldown_left: float = 0.0
var _poster_normal: Vector3
var _poster_visual_rest: Transform3D
var _state_left: float = 0.0
var _flash_left: float = 0.0
var _wall_slide_left: float = 0.0
var _wall_slide_direction: Vector3 = Vector3.ZERO
var _combo_index: int = 0
var _hiccup_wait: float = 0.0
var _hiccup_left: float = 0.0
var _trip_wait: float = 0.0
var hiccup_active: bool:
	get:
		return _hiccup_left > 0.0


func _enter_tree() -> void:
	var life: Health = $Health
	life.max_health = stats.max_health


func _ready() -> void:
	_hurtbox.accepts_hit = _can_receive_hit
	_hurtbox.hit_received.connect(_on_hit_received)
	health.died.connect(_on_died)
	_plane.layer_changed.connect(_on_layer_changed)
	_edit.released.connect(_on_edit_released)
	Dimension.layer_changed.connect(_on_hero_layer_changed)
	Trust.watch_enemy(defeated)


func is_stunned() -> bool:
	return state in [State.HITSTUN, State.LAUNCHED, State.KNOCKDOWN]


## Atordoa pelo tempo dado. Devolve false se não pegou (morto, lançado, armadura).
func stun(duration: float) -> bool:
	if state in [State.DEAD, State.LAUNCHED]:
		return false
	velocity.x = 0.0
	velocity.z = 0.0
	var remaining := _state_left if state == State.HITSTUN else 0.0
	_set_state(State.HITSTUN, maxf(remaining, duration))
	return true


## Cola no muro que está junto à cápsula. Usado pelo Tele Push após mover o alvo.
func pin_to_wall(normal: Vector3, duration: float) -> bool:
	var horizontal := Vector3(normal.x, 0.0, normal.z).normalized()
	if absf(normal.y) >= 0.3 or horizontal.is_zero_approx():
		return false
	var wall := _probe_wall(horizontal, _body_collider.position.y)
	return not wall.is_empty() and _pin_at_wall(horizontal, wall.position, duration)


func unpin_from_wall() -> void:
	if not wall_pinned:
		return
	_poster_left = 0.0
	_splat_cooldown_left = SPLAT_COOLDOWN
	_state_left = 0.0
	_visual.transform = _poster_visual_rest
	_visual.reset_physics_interpolation()
	refresh_poster_paper()


## Põe ou tira o traço de papel conforme o estado: cartaz ou exilado têm, o resto não.
## A PlaneLock aplica o papel do Exílio antes de emitir a troca de camada.
func refresh_poster_paper() -> void:
	PaperFlatten.set_paper(_poster_model, wall_pinned or _plane.is_drawn())


func _probe_wall(normal: Vector3, height: float) -> Dictionary:
	var origin := global_position + Vector3.UP * height
	var reach := (_body_collider.shape as CapsuleShape3D).radius + 0.4
	var ray := PhysicsRayQueryParameters3D.create(origin, origin - normal * reach, 1)
	ray.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider is CharacterBody3D:
		return {}
	var surface_normal: Vector3 = hit.normal
	if absf(surface_normal.y) >= 0.3 or surface_normal.dot(normal) < 0.9:
		return {}
	return hit


func _try_wall_splat(before_slide: Vector3) -> bool:
	if state not in [State.HITSTUN, State.LAUNCHED] or _splat_cooldown_left > 0.0 \
			or stats.wall_splat_speed <= 0.0 or not _plane.is_with_hero() or _plane.is_drawn():
		return false
	for slide_index in get_slide_collision_count():
		var slide := get_slide_collision(slide_index)
		for contact in slide.get_collision_count():
			var normal := slide.get_normal(contact)
			if absf(normal.y) >= 0.3 or slide.get_collider(contact) is CharacterBody3D:
				continue
			var horizontal := Vector3(normal.x, 0.0, normal.z).normalized()
			if -before_slide.dot(horizontal) < stats.wall_splat_speed:
				continue
			if (PhysicsServer3D.body_get_collision_layer(slide.get_collider_rid(contact)) & 1) == 0:
				continue
			# O muro alto tem de ser a mesma face da batida: uma caixa baixa com um muro logo
			# atrás não conta, senão o desenho ficaria colado no ar, na frente do muro.
			var contact_point := slide.get_position(contact)
			var chest := _probe_wall(horizontal, 1.5)
			if chest.is_empty() or absf(((chest.position as Vector3) - contact_point).dot(horizontal)) > WALL_FACE_TOLERANCE:
				continue
			if _pin_at_wall(horizontal, contact_point, stats.poster_duration):
				return true
	return false


func _pin_at_wall(normal: Vector3, surface: Vector3, duration: float) -> bool:
	# Congelado pode colar (Tele Push durante a Pausa): o relógio do cartaz espera o tempo voltar.
	# Suspenso pelo Estalo Apontado, não: a subida continua mexendo na altura do corpo.
	if wall_pinned or duration <= 0.0 or stats.wall_splat_speed <= 0.0 or _edit.suspended \
			or _edit.gravity_scale < 0.0 or not _can_receive_hit() or not _plane.is_with_hero() \
			or _plane.is_drawn():
		return false
	# Quem já está lançado também pode colar. O atordoamento comum recusa esse estado.
	if state == State.LAUNCHED:
		_set_state(State.HITSTUN, duration)
	elif not stun(duration):
		return false
	_poster_left = duration
	_poster_normal = normal
	_poster_visual_rest = _visual.transform
	velocity = Vector3.ZERO
	_hiccup_left = 0.0
	_hiccup_wait = 0.0
	var thickness := 0.35 if _plane.on_plane else 0.06
	var facing := Basis.looking_at(normal) * Basis.from_scale(_visual.global_basis.get_scale())
	_visual.global_basis = PaperFlatten.flatten(normal, thickness) * facing
	_visual.global_position = Vector3(surface.x, _visual.global_position.y, surface.z) + normal * POSTER_WALL_INSET
	_visual.reset_physics_interpolation()
	PaperFlatten.set_paper(_poster_model, true)
	_flash_left = 0.08
	_body.material_override = flash_material
	_play_poster_sound("hit_heavy")
	return true


func _peel_from_wall(up_speed: float, outward_speed: float) -> void:
	unpin_from_wall()
	velocity = _poster_normal * outward_speed + Vector3.UP * up_speed
	_set_state(State.LAUNCHED)


func _peel_from_hit() -> void:
	_peel_from_wall(stats.peel_launch.y, stats.peel_launch.z)
	_play_poster_sound("whoosh")


func _play_poster_sound(sound: StringName) -> void:
	var hero := get_tree().get_first_node_in_group(&"player")
	var sounds := hero.get_node_or_null(^"Sounds") as HeroSounds if hero else null
	if sounds:
		sounds.play(sound)


## Colado em cima de outro (Recortar e colar): dano e atordoamento, respeitando a
## invulnerabilidade e a armadura de quem tiver.
func take_teleport_impact(damage: float, stun_time: float) -> void:
	if not _can_receive_hit():
		return
	health.damage(damage)
	stun(stun_time)


func _can_receive_hit() -> bool:
	return state != State.DEAD


# O herói saiu da camada deste capanga: ele perde o alvo (não enxerga outras dimensões).
func _on_hero_layer_changed(_new_layer: int, _previous_layer: int) -> void:
	_trip_wait = 0.0
	# Um cartaz no Real que ficou para trás continua colado. Num plano 2D, não: a volta do
	# herói reposiciona o corpo no plano novo e arrastaria o desenho para longe do muro.
	if wall_pinned and _plane.on_plane:
		unpin_from_wall()
	if not _plane.is_with_hero() and state in [State.CHASE, State.WINDUP, State.ATTACK]:
		_attacks.cancel()
		_clear_windup()
		_set_state(State.IDLE)


func _on_layer_changed(_layer: int) -> void:
	unpin_from_wall()
	_hiccup_wait = 0.0
	_hiccup_left = 0.0
	_trip_wait = 0.0
	# Exilado: larga o golpe que preparava (sem o vermelho do preparo) e vira desenho em pé
	# na cor normal.
	if _plane.is_exiled() and state != State.DEAD:
		_set_state(State.IDLE)
		_flash_left = 0.0
		_body.material_override = null
		_body.scale = Vector3.ONE
	if _plane.on_plane and is_instance_valid(_player):
		var side := (_player.global_position - global_position).dot(Dimension.plane_axis)
		if not is_zero_approx(side):
			_face(Dimension.plane_axis * signf(side))


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	var hiccup := _tick_hiccup(delta)
	if state == State.DEAD or _edit.frozen:
		return
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		if _flash_left == 0.0:
			_body.material_override = null
	_splat_cooldown_left = maxf(0.0, _splat_cooldown_left - delta)
	if wall_pinned:
		if _edit.gravity_scale < 0.0:
			unpin_from_wall()
		elif _poster_left > delta:
			_poster_left -= delta
			return
		else:
			_peel_from_wall(0.0, 1.0)

	if hiccup:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity = _edit.apply_gravity(velocity, stats.gravity, delta)
		move_and_slide()
		return

	_state_left = maxf(0.0, _state_left - delta)
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group(&"player") as PlayerController
	# Jogado em outra dimensão: congelado no chão como desenho, só a gravidade age.
	if _plane.is_exiled():
		velocity.x = 0.0
		velocity.z = 0.0
		velocity = _edit.apply_gravity(velocity, stats.gravity, delta)
		move_and_slide()
		return
	var offset := Vector3.ZERO
	var engaged := false
	if _player and not _player.health.is_dead() and _can_receive_hit() and _plane.is_with_hero():
		offset = _plane.constrain_velocity(_player.global_position - global_position)
		engaged = not calm and (hunting or offset.length() <= stats.aggro_range)
	if not engaged and state in [State.CHASE, State.WINDUP, State.ATTACK]:
		_set_state(State.IDLE)

	var began_in_grounded_chase := state == State.CHASE and is_on_floor()
	match state:
		State.IDLE:
			_steer(Vector3.ZERO, delta)
			if engaged:
				_set_state(State.CHASE)
		State.CHASE:
			_chase(offset, delta)
		State.WINDUP:
			if _state_left > 0.0:
				var progress := 1.0 - _state_left / stats.windup_time
				_body.scale = Vector3.ONE * lerpf(1.02, 1.1, progress)
			else:
				_begin_attack()
		State.ATTACK:
			_tick_attack(delta)
		State.RECOVER:
			_space_from_target(offset, delta)
			if _state_left == 0.0:
				_set_state(State.CHASE if engaged else State.IDLE)
		State.HITSTUN:
			if _state_left == 0.0:
				_set_state(State.CHASE if engaged else State.IDLE)
		State.KNOCKDOWN:
			_steer(Vector3.ZERO, delta)
			if _state_left == 0.0:
				_set_state(State.CHASE if engaged else State.IDLE)
		State.LAUNCHED:
			pass

	if _edit.gravity_scale < 0.0 and state != State.LAUNCHED:
		_set_state(State.LAUNCHED)
	velocity = _edit.apply_gravity(velocity, stats.gravity, delta)
	velocity = _plane.constrain_velocity(velocity)
	var before_slide := velocity
	move_and_slide()
	_keep_personal_space()
	_plane.correct_drift()
	var fall := _edit.consume_fall_damage()
	if fall > 0.0:
		_flash_left = 0.12
		_body.material_override = flash_material
		health.damage(fall)
		if state != State.DEAD:
			_set_state(State.KNOCKDOWN, stats.getup_time)
	# Depois do dano de queda: quem aterrissou da queda do Estalo cai, não vira cartaz.
	if _try_wall_splat(before_slide):
		return
	if state == State.LAUNCHED and is_on_floor():
		_set_state(State.KNOCKDOWN, stats.getup_time)
	if began_in_grounded_chase and state == State.CHASE and is_on_floor():
		_tick_trip(delta)


func _tick_hiccup(delta: float) -> bool:
	var style: RealityStyle
	if not immune_to_layer_effects and state != State.DEAD and not _edit.frozen and not wall_pinned \
			and Dimension.is_2d() and _plane.layer == Dimension.layer:
		style = Dimension.layer_style(Dimension.layer)
	# Só trava de pé, no chão e, num golpe, ainda no preparo: no ar ou atordoado a travada
	# comeria o recuo, o lançamento e o dano de queda; com a hitbox aberta, acertaria parada.
	var can_start := is_on_floor() and not is_stunned() and (state != State.ATTACK or _attacks.is_in_startup())
	if not style or style.enemy_hiccup_interval == Vector2.ZERO or style.enemy_hiccup_length <= 0.0:
		_hiccup_wait = 0.0
		_hiccup_left = 0.0
		return false

	if hiccup_active:
		_hiccup_left = maxf(0.0, _hiccup_left - delta)
		return hiccup_active

	if _hiccup_wait <= 0.0:
		var interval := style.enemy_hiccup_interval
		_hiccup_wait = randf_range(interval.x, interval.y)
	_hiccup_wait -= delta
	if _hiccup_wait <= 0.0:
		if can_start:
			_hiccup_left = style.enemy_hiccup_length
		else:
			_hiccup_wait = 0.05
	return hiccup_active


func _tick_trip(delta: float) -> void:
	if immune_to_layer_effects or wall_pinned or not Dimension.is_2d() or _plane.layer != Dimension.layer:
		return
	var style := Dimension.layer_style(Dimension.layer)
	if not style or style.enemy_trip_interval == Vector2.ZERO or style.enemy_trip_length <= 0.0:
		return
	if Vector2(velocity.x, velocity.z).length_squared() <= TRIP_MIN_SPEED * TRIP_MIN_SPEED:
		return
	# Mede o deslocamento após as colisões para ignorar quem corre contra uma parede.
	var horizontal := _plane.constrain_velocity(get_real_velocity())
	horizontal.y = 0.0
	if horizontal.length_squared() <= TRIP_MIN_SPEED * TRIP_MIN_SPEED:
		return
	if _trip_wait <= 0.0:
		var interval := style.enemy_trip_interval
		_trip_wait = randf_range(interval.x, interval.y)
	_trip_wait -= delta
	if _trip_wait <= 0.0:
		velocity = horizontal.normalized() * TRIP_IMPULSE_SPEED
		_set_state(State.KNOCKDOWN, style.enemy_trip_length)


# Distância horizontal até o herói (INF se ele não estiver nesta camada).
func _hero_gap() -> float:
	if not is_instance_valid(_player) or not _plane.is_with_hero():
		return INF
	var offset := _player.global_position - global_position
	offset.y = 0.0
	return offset.length()


# Os corpos não colidem entre si; sem isto o capanga atravessa o herói no passo do golpe
# ou quando o herói anda para cima dele. Empurra para fora do raio, sem mexer no herói.
func _keep_personal_space() -> void:
	if state in [State.LAUNCHED, State.DEAD] or _passes_through_hero() or not is_instance_valid(_player) or not _plane.is_with_hero():
		return
	# Em modo Desenho o herói é uma pintura intocável: não empurra ninguém.
	if _player.paper_mode or _player.wall_mode:
		return
	if absf(_player.global_position.y - global_position.y) > 1.5:
		return
	var away := global_position - _player.global_position
	away.y = 0.0
	if Dimension.is_2d():
		away = Dimension.plane_axis * away.dot(Dimension.plane_axis)
	var gap := away.length()
	if gap >= PERSONAL_SPACE:
		return
	if gap < 0.01:
		away = -_player.facing_direction
		away.y = 0.0
		gap = 0.0
	global_position += away.normalized() * (PERSONAL_SPACE - gap)
	var inward := -away.normalized().dot(Vector3(velocity.x, 0.0, velocity.z))
	if inward > 0.0:
		velocity -= -away.normalized() * inward


## Golpes feitos para atravessar o herói (a investida da chefe) devolvem true.
func _passes_through_hero() -> bool:
	return false


## Volta de outra dimensão: sai do desenho lançado para o alto, aberto ao combo.
func pop_from_exile() -> void:
	if state == State.DEAD:
		return
	unpin_from_wall()
	velocity = Vector3.UP * 9.0
	_set_state(State.LAUNCHED)


func _begin_attack() -> void:
	_combo_index = 0
	_set_state(State.ATTACK)
	_attacks.start_attack(stats.attack)


func _tick_attack(delta: float) -> void:
	_attacks.process_attack(delta, is_on_floor())
	if _attacks.just_activated:
		_clear_windup()
	# Passo à frente na preparação do golpe (AttackData.lunge_speed).
	var lunge := _attacks.get_lunge_speed()
	if lunge > 0.0 and _hero_gap() > PERSONAL_SPACE + 0.2:
		var yaw := _visual.rotation.y
		velocity.x = -sin(yaw) * lunge
		velocity.z = -cos(yaw) * lunge
	else:
		_steer(Vector3.ZERO, delta)
	if not _attacks.is_attacking() and not _continue_combo():
		_set_state(State.RECOVER, stats.attack_cooldown)


# Sequência de golpes (EnemyStats.combo): emenda o próximo se o herói ainda
# estiver ao alcance, virando para ele entre um golpe e outro.
func _continue_combo() -> bool:
	if _combo_index >= stats.combo.size() or not is_instance_valid(_player) or not _plane.is_with_hero():
		return false
	var offset := _plane.constrain_velocity(_player.global_position - global_position)
	if offset.length() > stats.combo_reach:
		return false
	var horizontal := Vector3(offset.x, 0.0, offset.z)
	if not horizontal.is_zero_approx():
		_face(horizontal)
	_attacks.start_attack(stats.combo[_combo_index])
	_combo_index += 1
	return true


func _chase(offset: Vector3, delta: float) -> void:
	var horizontal := Vector3(offset.x, 0.0, offset.z)
	if not horizontal.is_zero_approx():
		_face(horizontal)
	if _wall_slide_left == 0.0 and is_on_wall():
		var tangent := get_wall_normal().cross(Vector3.UP)
		_wall_slide_direction = _plane.constrain_velocity(tangent).normalized()
		if _wall_slide_direction.dot(horizontal) < 0.0:
			_wall_slide_direction = -_wall_slide_direction
		if not _wall_slide_direction.is_zero_approx():
			_wall_slide_left = WALL_SLIDE_TIME
	if _wall_slide_left > 0.0:
		_wall_slide_left = maxf(0.0, _wall_slide_left - delta)
		_steer_toward_direction(_wall_slide_direction, delta)
	elif _attackers >= MAX_ATTACKERS:
		_space_from_target(offset, delta)
	elif offset.length() <= stats.attack_range and is_on_floor():
		_set_state(State.WINDUP, stats.windup_time)
	else:
		_steer_toward_direction(horizontal.normalized(), delta)


func _space_from_target(offset: Vector3, delta: float) -> void:
	var horizontal := Vector3(offset.x, 0.0, offset.z)
	var direction := Vector3.ZERO
	if horizontal.length() > stats.preferred_distance + 1.0:
		direction = horizontal.normalized()
	elif horizontal.length() < stats.preferred_distance:
		direction = -horizontal.normalized()
	elif stats.circle_speed > 0.0 and not horizontal.is_zero_approx():
		# Na distância certa, rodeia o herói em vez de ficar parado esperando a vez.
		var side := 1.0 if get_instance_id() % 2 == 0 else -1.0
		direction = horizontal.normalized().cross(Vector3.UP) * side * stats.circle_speed / maxf(stats.move_speed, 0.1)
	_steer_toward_direction(direction, delta)


func _steer_toward_direction(direction: Vector3, delta: float) -> void:
	var separation := Vector3.ZERO
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if not enemy or enemy == self:
			continue
		var other_plane := enemy.get_node_or_null(^"PlaneLock") as PlaneLock
		if other_plane and other_plane.layer != _plane.layer:
			continue
		var away := global_position - enemy.global_position
		var distance := away.length()
		if distance >= SEPARATION_RADIUS:
			continue
		away.y = 0.0
		if _plane.on_plane:
			away = Dimension.plane_axis * away.dot(Dimension.plane_axis)
		if away.is_zero_approx():
			var axis := Dimension.plane_axis if _plane.on_plane else Vector3.RIGHT
			away = axis if get_instance_id() < enemy.get_instance_id() else -axis
		separation += away.normalized() * (1.0 - distance / SEPARATION_RADIUS)
	_steer((direction + separation) * stats.move_speed, delta)


func _face(direction: Vector3) -> void:
	_visual.rotation.y = atan2(-direction.x, -direction.z)


func _steer(desired: Vector3, delta: float) -> void:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.move_toward(desired, stats.acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z


func _holds_token() -> bool:
	return state == State.WINDUP or state == State.ATTACK


func _clear_windup() -> void:
	_body.scale = Vector3.ONE
	_body.material_override = null


func _set_knockdown_visual(knocked_down: bool) -> void:
	_visual.scale = Vector3(1.2, 0.55, 1.2) if knocked_down else Vector3.ONE
	var height := _hurtbox_height * 0.5 if knocked_down else _hurtbox_height
	_hurtbox_capsule.set_deferred(&"height", height)
	_hurtbox_collision.set_deferred(&"position",
			_hurtbox_position + Vector3.UP * ((height - _hurtbox_height) * 0.5))


func _set_state(next: State, duration: float = 0.0) -> void:
	var held_token := _holds_token()
	if state == State.ATTACK:
		_attacks.cancel()
	if held_token and next != State.ATTACK:
		_clear_windup()
	if state == State.CHASE:
		_wall_slide_left = 0.0
	if state == State.KNOCKDOWN:
		_set_knockdown_visual(false)
	state = next
	_state_left = duration
	if _holds_token() != held_token:
		_attackers += 1 if _holds_token() else -1
	match state:
		State.WINDUP:
			velocity.x = 0.0
			velocity.z = 0.0
			_flash_left = 0.0
			_body.material_override = windup_material
			_body.scale = Vector3.ONE * 1.02
		State.KNOCKDOWN:
			_set_knockdown_visual(true)


func _on_edit_released(knockback: Vector3, hitstun: float) -> void:
	if state == State.DEAD or knockback.is_zero_approx():
		return
	if wall_pinned:
		_peel_from_hit()
		return
	velocity = _plane.constrain_velocity(knockback)
	if velocity.y > stats.knockdown_threshold_y:
		_set_state(State.LAUNCHED)
	else:
		_set_state(State.HITSTUN, hitstun)


func _on_hit_received(hit: HitData) -> void:
	health.damage(hit.damage)
	if state == State.DEAD:
		return
	_react_to_hit(hit)


func _react_to_hit(hit: HitData) -> void:
	if _edit.frozen:
		# Congelado (até colado na parede): o golpe fica guardado e o cartaz continua.
		_edit.store_hit(hit)
	elif wall_pinned:
		_peel_from_hit()
	else:
		# A pancada interrompe a travada para aplicar o recuo e o atordoamento na hora,
		# e a próxima travada é sorteada de novo.
		_hiccup_left = 0.0
		_hiccup_wait = 0.0
		velocity = _plane.constrain_velocity(hit.knockback_world)
		if state == State.KNOCKDOWN:
			velocity.y = minf(0.0, velocity.y)
			_state_left = maxf(_state_left, hit.hitstun)
		elif velocity.y > stats.knockdown_threshold_y or state == State.LAUNCHED:
			_set_state(State.LAUNCHED)
		else:
			_set_state(State.HITSTUN, hit.hitstun)
	# Depois da troca de estado: sair do preparo limpa o material e apagaria o lampejo.
	_flash_left = 0.08
	_body.material_override = flash_material


func _on_died() -> void:
	unpin_from_wall()
	_hiccup_left = 0.0
	var was_launched := state == State.LAUNCHED
	_set_state(State.DEAD)
	velocity = Vector3.ZERO
	_body.material_override = flash_material
	var death := create_tween()
	death.tween_property(_visual, "scale", Vector3.ZERO, 0.25)
	death.parallel().tween_callback(_body.set_material_override.bind(null)).set_delay(0.08)
	death.tween_callback(queue_free)
	defeated.emit(was_launched)
	died.emit()


func _exit_tree() -> void:
	if _holds_token():
		_attackers -= 1
