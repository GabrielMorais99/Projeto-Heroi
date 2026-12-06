class_name HeroSounds
extends Node
## Sons do herói e dos poderes. Só escuta sinais; não muda nada do jogo.
## Os arquivos são gerados por tools/make_sounds.py (síntese própria).

const FOLDER := "res://assets/audio/"
## Estalo de realidade (reality_snap) -> sons que tocam.
const SNAP_SOUNDS: Dictionary[StringName, PackedStringArray] = {
	&"paper": ["snap", "shift"], &"pause": ["snap", "freeze"], &"resume": ["snap", "resume"],
	&"invert": ["snap", "shift"], &"echo": ["snap"], &"banish": ["snap", "shift"],
	&"transmute_sword": ["snap", "blade"], &"sword_break": ["dissolve"],
	&"dimension_cut": ["blade", "shift"],
	&"point_snap": ["snap", "freeze"],
	&"teleport": ["snap", "shift"], &"combo": ["snap"], &"pick": ["pickup"],
	&"transmute_beam": ["snap", "beam"], &"transmute_blade": ["snap", "blade"],
	&"transmute_burst": ["snap", "burst"], &"transmute_shrink": ["snap", "shrink"],
	&"transform": ["transform"], &"revert": ["resume"],
}
const HEAVY_ATTACKS: Array[StringName] = [&"heavy_1", &"launcher", &"air_heavy", &"light_3", &"sword_light_3", &"sword_heavy", &"dimension_cut"]

@export_range(-40.0, 6.0) var volume_db: float = -10.0
@export_range(1, 32) var voices: int = 8
## A esquiva é silenciosa por padrão: num bando ela acontece o tempo todo e vira ruído.
@export var dodge_sound: bool = false
## Som da esquiva: volume relativo e intervalo mínimo entre dois (s).
@export_range(-40.0, 0.0) var dodge_db: float = -14.0
@export var dodge_gap: float = 0.45

var _streams: Dictionary[String, AudioStream] = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _last_dodge_msec: int = -100000

@onready var _player := get_parent() as PlayerController


func _ready() -> void:
	for i in maxi(voices, 1):
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_players.append(voice)
	_player.reality_snap.connect(_on_reality_snap)
	_player.attack_hit.connect(_on_attack_hit)
	_player.dashed.connect(play.bind("dash"))
	_player.jumped.connect(play.bind("jump", -6.0))
	_player.landed.connect(play.bind("land", -4.0))
	_player.prescience_dodged.connect(_on_dodged)
	(_player.get_node(^"AttackRunner") as AttackRunner).attack_started.connect(_on_attack_started)
	Dimension.shift_performed.connect(func() -> void:
		play("snap")
		play("shift"))
	var fx := _player.get_node_or_null(^"Fx") as HeroFx
	if fx:
		fx.dissolved.connect(play.bind("dissolve", -3.0))


# Para tudo ao sair: um som ainda tocando segura o arquivo aberto no encerramento.
func _exit_tree() -> void:
	for voice in _players:
		voice.stop()
		voice.stream = null
	_streams.clear()


func play(sound: String, offset_db: float = 0.0) -> void:
	if not _streams.has(sound):
		var path := FOLDER + sound + ".wav"
		_streams[sound] = load(path) as AudioStream if ResourceLoader.exists(path) else null
	var stream := _streams[sound]
	if not stream or _players.is_empty():
		return
	var voice := _free_voice()
	voice.stream = stream
	voice.volume_db = volume_db + offset_db
	voice.pitch_scale = randf_range(0.95, 1.06)
	voice.play()


# Prefere uma voz parada; só corta um som tocando quando todas estão ocupadas.
func _free_voice() -> AudioStreamPlayer:
	for i in _players.size():
		var voice := _players[(_next + i) % _players.size()]
		if not voice.playing:
			_next = (_next + i + 1) % _players.size()
			return voice
	var oldest := _players[_next]
	_next = (_next + 1) % _players.size()
	return oldest


# Num bando, os desvios vêm em rajada: o som é baixo e não se repete em menos de `dodge_gap`.
func _on_dodged(_perfect: bool) -> void:
	if not dodge_sound:
		return
	var now := Time.get_ticks_msec()
	if now - _last_dodge_msec < dodge_gap * 1000.0:
		return
	_last_dodge_msec = now
	play("dodge", dodge_db)


func _on_reality_snap(kind: StringName) -> void:
	for sound: String in SNAP_SOUNDS.get(kind, PackedStringArray(["snap"])):
		play(sound)


func _on_attack_started(attack: AttackData) -> void:
	play("whoosh_heavy" if attack.id in HEAVY_ATTACKS else "whoosh", -5.0)


func _on_attack_hit(attack: AttackData, _target: Hurtbox) -> void:
	if String(attack.id).begins_with("transmute"):
		return
	play("hit_heavy" if attack.id in HEAVY_ATTACKS else "hit")
