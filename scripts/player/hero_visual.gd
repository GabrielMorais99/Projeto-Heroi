class_name HeroVisual
extends Node3D
## Modelo animado do protagonista (VRM) no lugar da cápsula.
## Só observa o PlayerController (sinais e estado público); não muda a lógica de jogo.
## O VRM olha para +Z e o jogo usa -Z como frente: este nó entra girado 180° na cena.

const LIBRARY: StringName = &"p"

@export var model_scene: PackedScene
@export var animations: AnimationLibrary
## Golpe (AttackData.id) -> animação da biblioteca.
@export var attack_animations: Dictionary[StringName, StringName] = {
	&"light_1": &"Punch_Jab",
	&"light_2": &"Punch_Cross",
	&"light_3": &"Melee_Hook",
	&"heavy_1": &"Melee_Hook",
	&"launcher": &"Punch_Cross",
	&"air_light_1": &"Punch_Jab",
	&"air_light_2": &"Punch_Cross",
	&"air_heavy": &"Sword_Attack",
}
@export var idle_animation: StringName = &"Idle"
@export var jog_animation: StringName = &"Jog_Fwd"
@export var sprint_animation: StringName = &"Sprint"
@export var air_animation: StringName = &"Jump"
@export var jump_animation: StringName = &"Jump_Start"
@export var hit_animation: StringName = &"Hit_Chest"
@export var snap_animation: StringName = &"Spell_Simple_Shoot"
## Velocidade (m/s) em que cada ciclo foi animado; usada para os pés não patinarem.
@export var jog_reference_speed: float = 3.6
@export var sprint_reference_speed: float = 7.0
## Acima desta fração da velocidade máxima o herói usa a corrida.
@export_range(0.0, 1.0) var sprint_threshold: float = 0.6
## Malha da cápsula antiga: o controlador pisca o dano nela; copiamos para o modelo.
@export var flash_source: GeometryInstance3D

var _player: PlayerController
var _player_animations: AnimationPlayer
var _meshes: Array[GeometryInstance3D] = []
var _action_left: float = 0.0
var _flash: Material


func _ready() -> void:
	_player = owner as PlayerController
	if not model_scene or not animations or not _player:
		push_warning("HeroVisual sem modelo, animações ou PlayerController.")
		set_process(false)
		return
	var model := model_scene.instantiate() as Node3D
	add_child(model)
	_player_animations = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_player_animations.add_animation_library(LIBRARY, animations)
	for mesh: Node in model.find_children("*", "GeometryInstance3D", true, false):
		_meshes.append(mesh as GeometryInstance3D)
	_player.jumped.connect(_on_jumped)
	var attacks := _player.get_node(^"AttackRunner") as AttackRunner
	attacks.attack_started.connect(_on_attack_started)
	attacks.attack_ended.connect(_on_attack_ended)
	(_player.get_node(^"Hurtbox") as Hurtbox).hit_received.connect(_on_hit_received)
	# Os @onready do PlayerController ainda não existem aqui (filho fica pronto antes do pai).
	(_player.get_node(^"EditCaster") as EditCaster).edit_cast.connect(_on_edit_cast)
	Dimension.shift_performed.connect(_play_snap)
	_play(idle_animation, 0.0)


func _process(delta: float) -> void:
	_sync_flash()
	if _action_left > 0.0:
		_action_left = maxf(0.0, _action_left - delta)
		return
	if not _player.is_on_floor():
		_play(air_animation, 0.12)
		return
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	if speed < 0.4:
		_play(idle_animation, 0.2)
	elif _player.is_invulnerable or speed > _player.stats.move_speed * sprint_threshold:
		_play(sprint_animation, 0.12, clampf(speed / sprint_reference_speed, 0.8, 2.2))
	else:
		_play(jog_animation, 0.15, clampf(speed / jog_reference_speed, 0.6, 1.6))


func _play(animation: StringName, blend: float, speed: float = 1.0) -> void:
	var full := StringName("%s/%s" % [LIBRARY, animation])
	if not _player_animations.has_animation(full):
		return
	if _player_animations.current_animation == full:
		_player_animations.speed_scale = speed
		return
	_player_animations.speed_scale = speed
	_player_animations.play(full, blend)


## Toca uma ação inteira em `duration` segundos e segura a locomoção nesse tempo.
func _play_action(animation: StringName, duration: float, blend: float = 0.06) -> void:
	var full := StringName("%s/%s" % [LIBRARY, animation])
	if not _player_animations.has_animation(full) or duration <= 0.0:
		return
	var length := _player_animations.get_animation(full).length
	_player_animations.speed_scale = clampf(length / duration, 0.8, 3.0)
	_player_animations.stop()
	_player_animations.play(full, blend)
	_action_left = duration


func _on_jumped() -> void:
	_play_action(jump_animation, 0.18)


func _on_attack_started(attack: AttackData) -> void:
	var animation: StringName = attack_animations.get(attack.id, &"")
	if animation.is_empty():
		return
	var frames := attack.startup_frames + attack.active_frames + attack.recovery_frames
	_play_action(animation, frames / AttackRunner.FRAMES_PER_SECOND)


func _on_attack_ended() -> void:
	_action_left = 0.0


func _on_hit_received(hit: HitData) -> void:
	_play_action(hit_animation, maxf(hit.hitstun, 0.2))


func _on_edit_cast(_edit: RealityEdit) -> void:
	_play_snap()


## Estalo: só quando o herói está livre, para não cortar golpe nem reação.
func _play_snap() -> void:
	if _action_left > 0.0 or not _player.is_on_floor():
		return
	_play_action(snap_animation, 0.4, 0.08)


func _sync_flash() -> void:
	var wanted: Material = flash_source.material_override if flash_source else null
	if wanted == _flash:
		return
	_flash = wanted
	for mesh in _meshes:
		mesh.material_overlay = _flash
