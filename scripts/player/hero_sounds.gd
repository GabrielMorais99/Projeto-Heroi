class_name HeroSounds
extends Node
## Sons do herói e dos poderes. Só escuta sinais; não muda nada do jogo.
## Os arquivos são gerados por tools/make_sounds.py (síntese própria).

const FOLDER := "res://assets/audio/"
## Estalo de realidade (reality_snap) -> sons que tocam.
const SNAP_SOUNDS: Dictionary[StringName, PackedStringArray] = {
	&"paper": ["snap", "shift"], &"pause": ["snap", "freeze"], &"resume": ["snap", "resume"],
	&"invert": ["snap", "shift"], &"echo": ["snap"], &"banish": ["snap", "shift"],
	&"teleport": ["snap", "shift"], &"combo": ["shift"], &"pick": ["pickup"],
	&"transmute_beam": ["snap", "beam"], &"transmute_blade": ["snap", "blade"],
	&"transmute_burst": ["snap", "burst"], &"transmute_shrink": ["snap", "shrink"],
	&"transform": ["transform"], &"revert": ["resume"],
}
const HEAVY_ATTACKS: Array[StringName] = [&"heavy_1", &"launcher", &"air_heavy", &"light_3"]

@export_range(-40.0, 6.0) var volume_db: float = -6.0
@export var voices: int = 8

var _streams: Dictionary[String, AudioStream] = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0

@onready var _player := get_parent() as PlayerController


func _ready() -> void:
	for i in voices:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_players.append(voice)
	_player.reality_snap.connect(_on_reality_snap)
	_player.attack_hit.connect(_on_attack_hit)
	_player.dashed.connect(play.bind("dash"))
	_player.jumped.connect(play.bind("jump", -6.0))
	_player.landed.connect(play.bind("land", -4.0))
	_player.prescience_dodged.connect(func(_perfect: bool) -> void: play("dash", -8.0))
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
	if not stream:
		return
	var voice := _players[_next]
	_next = (_next + 1) % _players.size()
	voice.stream = stream
	voice.volume_db = volume_db + offset_db
	voice.pitch_scale = randf_range(0.95, 1.06)
	voice.play()


func _on_reality_snap(kind: StringName) -> void:
	for sound: String in SNAP_SOUNDS.get(kind, PackedStringArray(["snap"])):
		play(sound)


func _on_attack_started(attack: AttackData) -> void:
	play("whoosh_heavy" if attack.id in HEAVY_ATTACKS else "whoosh", -5.0)


func _on_attack_hit(attack: AttackData, _target: Hurtbox) -> void:
	if String(attack.id).begins_with("transmute"):
		return
	play("hit_heavy" if attack.id in HEAVY_ATTACKS else "hit")
