class_name EnemyLook
extends Node3D

# Visual de um inimigo (tarefas 012 e 013). Fica em Visual/Model, ao lado da
# cápsula `Body` que o EnemyGrunt usa para piscar e crescer no aviso. A cápsula
# e os outros irmãos ficam invisíveis; este nó instancia o modelo humanoide,
# copia da cápsula o material de aviso/dano e a escala, e escolhe a animação
# observando o inimigo (estado, velocidade, golpes e pancadas). Não muda a
# lógica: só observa.
#
# O modelo (EnemyLookModel) traz um AnimationPlayer e a tabela de animações.
# Nós do modelo com nome começando em "Spin" giram sempre.

const KNOCKDOWN_SQUASH := Vector3(1.2, 0.55, 1.2)
const BLEND: float = 0.2

@export var model_scene: PackedScene
@export var spin_speed: float = 2.5
@export_range(1.0, 60.0) var stepped_fps: float = 12.0
## Andando de lado, o corpo vira para onde anda até este ângulo (graus).
@export var strafe_turn: float = 60.0
## Cada indivíduo toca os ciclos um pouco mais rápido ou mais devagar (fração).
@export var pace_jitter: float = 0.08

@export_group("Tremor de impacto")
@export var shake_base_distance: float = 0.02
@export var shake_strength_distance: float = 0.05
@export var shake_frequency: float = 30.0

var _flinch: EnemyFlinch
var _shake_base: Vector3
var _shake_world: Vector3
var _shake_start: int
var _shake_duration: float
var _enemy: EnemyGrunt
var _body: MeshInstance3D
var _plane: PlaneLock
var _edit: EditTarget
var _model: EnemyLookModel
var _anim: AnimationPlayer
var _meshes: Array[GeometryInstance3D] = []
var _spinners: Array[Node3D] = []
var _shown_override: Material
var _state: int = -1
var _clock: float = 0.0
var _hit_count: int = 0
var _current: StringName
var _held: bool = false
var _pace: float = 1.0
var _turn: float = 0.0
var _animation_speed: float = 1.0
## Recuando: andando de costas. Com folga para não alternar no limite.
var _backing: bool = false
## Golpe em curso: tempo até o impacto; depois dele a animação segue em velocidade natural.
var _impact_left: float = 0.0
## Arremesso em curso: tempo em que a recuperação não troca a animação pela de parado.
var _follow_left: float = 0.0


func _ready() -> void:
	if not model_scene:
		return
	var node := get_parent()
	while node and not node is EnemyGrunt:
		node = node.get_parent()
	_enemy = node as EnemyGrunt
	if not _enemy:
		return
	_plane = _enemy.get_node_or_null(^"PlaneLock") as PlaneLock
	_edit = _enemy.get_node_or_null(^"EditTarget") as EditTarget
	if _edit:
		_edit.released.connect(_on_edit_released)
	_body = get_parent().get_node_or_null(^"Body") as MeshInstance3D
	for sibling: Node in get_parent().get_children():
		if sibling != self and sibling is GeometryInstance3D:
			(sibling as GeometryInstance3D).visible = false

	_model = model_scene.instantiate() as EnemyLookModel
	if not _model:
		push_warning("EnemyLook: a raiz do modelo precisa do script EnemyLookModel.")
		return
	add_child(_model)
	_shake_base = position
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_flinch = EnemyFlinch.new()
		(skeletons[0] as Skeleton3D).add_child(_flinch)
		_enemy.dissolving.connect(_flinch.reset_spring)
	for mesh: Node in _model.find_children("*", "GeometryInstance3D", true, false):
		_meshes.append(mesh as GeometryInstance3D)
	for spinner: Node in _model.find_children("Spin*", "Node3D", true, false):
		_spinners.append(spinner as Node3D)
	var players := _model.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		_anim = players[0] as AnimationPlayer
		# Avançamos na mão para a pose andar "em 2s" nas camadas 2D e parar na Pausa.
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		_pace = 1.0 + randf_range(-pace_jitter, pace_jitter)
		_play(_model.idle_animation)
		# Cada um começa num ponto do ciclo, para o grupo não se mexer em uníssono.
		if _anim.has_animation(_model.idle_animation):
			_anim.seek(randf() * _anim.get_animation(_model.idle_animation).length)

	var runner := _enemy.get_node_or_null(^"AttackRunner") as AttackRunner
	if runner:
		runner.attack_started.connect(_on_attack_started)
	_enemy.whiffed.connect(_on_whiffed)
	if _enemy.has_signal(&"shot_fired"):
		_enemy.connect(&"shot_fired", _on_shot_fired)
	var hurtbox := _enemy.get_node_or_null(^"Hurtbox") as Hurtbox
	if hurtbox:
		hurtbox.hit_received.connect(_on_hit_received)


func _process(delta: float) -> void:
	if not _model:
		return
	_update_hit_shake()
	_mirror_body()
	# Travado (Glitch) ou colado na parede como cartaz: a pose congela.
	var still := _enemy.hiccup_active or _enemy.wall_pinned
	if _flinch:
		_flinch.paused = still or (_edit and _edit.frozen)
	if _anim:
		_anim.speed_scale = 0.0 if still else _animation_speed
	if still:
		return
	if delta <= 0.0 or (_edit and _edit.frozen):
		return
	if _plane and _plane.on_plane:
		_clock += delta
		if _clock < 1.0 / stepped_fps:
			return
		delta = _clock
	_clock = 0.0
	for spinner: Node3D in _spinners:
		spinner.rotate_object_local(Vector3.UP, spin_speed * delta)
	if _anim:
		_turn = 0.0
		_choose_animation()
		if _impact_left > 0.0:
			_impact_left -= delta
			if _impact_left <= 0.0:
				_animation_speed = 1.0
				_anim.speed_scale = 1.0
		_follow_left = maxf(0.0, _follow_left - delta)
		_model.rotation.y = lerp_angle(_model.rotation.y, _turn, 1.0 - exp(-10.0 * delta))
		_anim.advance(delta)


func _mirror_body() -> void:
	var knocked := _enemy.state == EnemyGrunt.State.KNOCKDOWN
	var base := _body.scale if _body else Vector3.ONE
	scale = base / KNOCKDOWN_SQUASH if knocked else base
	var override := _body.material_override if _body else null
	if override != _shown_override:
		_shown_override = override
		for mesh: GeometryInstance3D in _meshes:
			mesh.material_override = override


func _choose_animation() -> void:
	var changed := _enemy.state != _state
	_state = _enemy.state
	match _state:
		EnemyGrunt.State.ATTACK:
			pass  # tocada pelo sinal do golpe
		EnemyGrunt.State.HITSTUN:
			# Atordoado sem pancada (Teleporte nas costas): reage do mesmo jeito.
			if changed:
				_play_hit_reaction()
		EnemyGrunt.State.WINDUP:
			if changed:
				var windup := _anim.get_animation(_model.windup_animation) if _anim.has_animation(_model.windup_animation) else null
				var fit := windup.length / maxf(_enemy.windup_total, 0.05) if windup else 1.0
				_play(_model.windup_animation, fit, true, true)
		EnemyGrunt.State.LAUNCHED:
			if changed:
				_play(_model.launched_animation, 1.0, true, true)
		EnemyGrunt.State.KNOCKDOWN:
			if _enemy.is_getting_up():
				if _current != _model.getup_animation and _anim.has_animation(_model.getup_animation):
					var length := _anim.get_animation(_model.getup_animation).length
					_play(_model.getup_animation, length / maxf(_enemy.stats.getup_duration, 0.001), true, true)
			elif _current == _model.getup_animation:
				_hold_prone()
			elif changed and _current != _model.launched_animation:
				_play(_model.down_animation, 2.5, true, true)
		EnemyGrunt.State.DEAD:
			if changed:
				if _current == _model.getup_animation or (_enemy.died_hard and _current == _model.down_animation):
					_hold_prone()
				elif _enemy.died_hard:
					if _current != _model.launched_animation:
						_play(_model.launched_animation, 1.0, true, true)
				else:
					_play(_model.down_animation, _model.death_speed, true, true)
		_:
			# O disparo sai quando o inimigo já se recupera: o arremesso vai até o fim.
			if _follow_left > 0.0 and _state == EnemyGrunt.State.RECOVER:
				return
			var flat := Vector3(_enemy.velocity.x, 0.0, _enemy.velocity.z)
			var speed := flat.length()
			if speed < 0.25:
				_play(_model.idle_animation, _pace)
				return
			# O inimigo olha para o herói enquanto rodeia ou recua: de lado o corpo vira
			# para onde anda; de costas o ciclo toca de trás para a frente.
			var facing := get_parent_node_3d().global_basis.orthonormalized()
			var ahead := flat.dot(-facing.z) / speed
			var aside := flat.dot(facing.x) / speed
			var direction := 1.0
			var limit := deg_to_rad(strafe_turn)
			# Entra em "de costas" bem para trás e só sai bem de lado: no limite o corpo
			# teria de girar 120° de uma vez, então ele não fica trocando.
			_backing = ahead < (-0.2 if _backing else -0.55)
			if _backing:
				direction = -1.0
				_turn = clampf(atan2(aside, -ahead), -limit, limit)
			else:
				_turn = clampf(atan2(-aside, ahead), -limit, limit)
			if speed < _model.run_threshold or direction < 0.0:
				_play(_model.walk_animation, direction * _pace * clampf(speed / _model.walk_reference_speed, 0.5, 2.0))
			else:
				_play(_model.run_animation, _pace * clampf(speed / _model.run_reference_speed, 0.6, 2.2))


func _hold_prone() -> void:
	if _anim.has_animation(_model.launched_animation):
		var end := _anim.get_animation(_model.launched_animation).length
		_play(_model.launched_animation, 1.0, true, true, end, _model.hit_blend)


# `hold`: ao acabar, fica parada no último quadro (golpes, aviso, queda).
# `start`: ponto (s) de onde a animação começa quando reinicia.
# `blend`: tempo de mistura; golpes rápidos pedem menos, para a preparação aparecer.
func _play(animation: StringName, speed: float = 1.0, restart: bool = false, hold: bool = false,
		start: float = 0.0, blend: float = BLEND) -> void:
	if not _anim or not _anim.has_animation(animation):
		return
	_held = hold
	_impact_left = 0.0
	_follow_left = 0.0
	_animation_speed = speed
	_anim.speed_scale = 0.0 if _enemy.hiccup_active or _enemy.wall_pinned else speed
	if animation == _current and not restart and _anim.is_playing():
		return
	_current = animation
	_anim.play(animation, blend)
	if restart:
		_anim.seek(start)


func _on_attack_started(attack: AttackData) -> void:
	if not _anim:
		return
	var animation: StringName = _model.attack_animations.get(attack.id, _model.default_attack)
	if not _anim.has_animation(animation):
		return
	var startup := attack.startup_frames / 60.0
	var impact: float = _model.attack_impacts.get(animation, 0.0)
	if impact > 0.0:
		# A preparação cabe no tempo do golpe (o impacto cai no quadro ativo) e o resto
		# segue em velocidade natural, em vez de espremer a animação inteira. Golpe sem
		# preparação própria (a chefe avisa antes) já começa no ponto do impacto.
		var speed := clampf(impact / startup, _model.windup_speed_min, _model.windup_speed_max) if startup > 0.0 else 1.0
		_play(animation, speed, true, true, maxf(0.0, impact - startup * speed), minf(BLEND, maxf(startup, 0.06) * 0.6))
		_impact_left = startup
		return
	var total := (attack.startup_frames + attack.active_frames + attack.recovery_frames) / 60.0
	_play(animation, _anim.get_animation(animation).length / maxf(total, 0.05), true, true)


# Disparo (o Recorte da chefe): o projétil já saiu, então o arremesso começa no ponto
# da soltura e segue até o fim, mesmo com o inimigo já em recuperação.
func _on_shot_fired(attack: AttackData) -> void:
	if not _anim or not attack or (_edit and _edit.frozen):
		return
	var animation: StringName = _model.attack_animations.get(attack.id, _model.default_attack)
	if not _anim.has_animation(animation):
		return
	var release: float = _model.attack_impacts.get(animation, 0.0)
	_play(animation, 1.0, true, true, release, 0.06)
	_follow_left = _anim.get_animation(animation).length - release
	_state = _enemy.state


# A pancada chega antes de o inimigo decidir como reage; a animação espera essa decisão.
func _on_hit_received(hit: HitData) -> void:
	if _enemy.state == EnemyGrunt.State.DEAD or (_edit and _edit.frozen):
		return
	if _enemy.state == EnemyGrunt.State.KNOCKDOWN and not (hit.force_knockdown and _enemy.stats.full_reactions):
		return
	var direction := hit.knockback_world
	direction.y = 0.0
	if direction.is_zero_approx() and is_instance_valid(hit.attacker):
		var runner := hit.attacker.get_node_or_null(^"AttackRunner") as AttackRunner
		direction = -runner.facing_node.global_basis.z if runner and runner.facing_node else -hit.attacker.global_basis.z
		direction.y = 0.0
	direction = direction.normalized()
	var frames := hit.attack.hitstop_frames if hit.attack else 0
	var strength := clampf(frames / 9.0, 0.3, 1.0) if hit.attack else 0.5
	if _flinch:
		_flinch.impulse(direction, strength)
	_shake_start = Time.get_ticks_usec()
	_shake_duration = frames / AttackRunner.FRAMES_PER_SECOND
	_shake_world = direction * (shake_base_distance + shake_strength_distance * strength)
	position = _shake_base
	_update_hit_shake()
	_react_to_hit.call_deferred()


func _update_hit_shake() -> void:
	if _shake_duration <= 0.0:
		return
	var elapsed := (Time.get_ticks_usec() - _shake_start) / 1_000_000.0
	var parent_basis := get_parent_node_3d().global_basis
	if elapsed >= _shake_duration or (_edit and _edit.frozen) or is_zero_approx(parent_basis.determinant()):
		position = _shake_base
		_shake_duration = 0.0
		return
	var wave := cos(TAU * shake_frequency * elapsed) * (1.0 - elapsed / _shake_duration)
	position = _shake_base + parent_basis.inverse() * (_shake_world * wave)


func _on_edit_released(knockback: Vector3, hitstun: float) -> void:
	if not knockback.is_zero_approx() or hitstun > 0.0:
		# O capanga decide a reação depois que o visual recebe o mesmo sinal.
		_react_to_hit.call_deferred()


func _react_to_hit() -> void:
	if not _anim or (_edit and _edit.frozen):
		return
	match _enemy.state:
		EnemyGrunt.State.LAUNCHED:
			_play(_model.launched_animation, 1.0, true, true, 0.0, _model.hit_blend)
		EnemyGrunt.State.HITSTUN:
			_play_hit_reaction()
		_:
			# Caído continua deitado; golpe absorvido (armadura da chefe) não corta o
			# ataque que ela continua fazendo.
			return
	_state = _enemy.state


func _on_whiffed(_perfect: bool) -> void:
	if _anim:
		_play_hit_reaction()
		_state = _enemy.state


# Alterna as reações para o combo do herói ter leitura.
func _play_hit_reaction() -> void:
	if _enemy.staggered and _anim.has_animation(_model.stagger_animation):
		var length := _anim.get_animation(_model.stagger_animation).length
		var speed := clampf(length / maxf(_enemy._state_left, 0.001), 0.8, 2.0)
		_play(_model.stagger_animation, speed, true, true, 0.0, _model.hit_blend)
		return
	if _model.hit_animations.is_empty():
		return
	_hit_count += 1
	_play(_model.hit_animations[_hit_count % _model.hit_animations.size()], 1.0, true, true, 0.0, _model.hit_blend)
