class_name StyleRank
extends Control
## Nota de estilo do combo (D, C, B, A, S, SS, SSS). Só mede o espetáculo: não libera nem
## bloqueia poder nenhum. Sobe com chutes variados, estalos e esquivas; cai com o tempo.

const RANKS: PackedStringArray = ["", "D", "C", "B", "A", "S", "SS", "SSS"]
const COLORS: Array[Color] = [
	Color.WHITE, Color(0.62, 0.66, 0.74), Color(0.45, 0.8, 1.0), Color(0.4, 1.0, 0.6),
	Color(1.0, 0.9, 0.3), Color(1.0, 0.6, 0.2), Color(1.0, 0.35, 0.5), Color(0.95, 0.3, 1.0),
]

## Pontos para subir uma nota e quanto se perde por segundo sem fazer nada.
@export var points_per_rank: float = 100.0
@export var decay_per_second: float = 22.0
@export var decay_delay: float = 1.6
@export var hit_points: float = 18.0
@export var new_move_bonus: float = 22.0
@export var repeat_penalty: float = 0.35
@export var snap_points: float = 45.0
@export var dodge_points: float = 30.0

var points: float = 0.0
var _recent: Array[StringName] = []
var _idle: float = 0.0
var _pulse: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func watch(player: PlayerController) -> void:
	player.attack_hit.connect(_on_attack_hit)
	player.reality_snap.connect(func(_kind: StringName) -> void: add(snap_points))
	player.prescience_dodged.connect(func(_perfect: bool) -> void: add(dodge_points))


func rank() -> int:
	return clampi(int(ceilf(points / points_per_rank)), 0, RANKS.size() - 1)


func add(amount: float) -> void:
	var before := rank()
	points = clampf(points + amount, 0.0, points_per_rank * (RANKS.size() - 1))
	_idle = 0.0
	if rank() != before:
		_pulse = 1.0
	queue_redraw()


func _on_attack_hit(attack: AttackData, _target: Hurtbox) -> void:
	var repeats := _recent.count(attack.id)
	_recent.append(attack.id)
	if _recent.size() > 4:
		_recent.pop_front()
	add(hit_points * pow(repeat_penalty, repeats) + (new_move_bonus if repeats == 0 else 0.0))


func _process(delta: float) -> void:
	_idle += delta
	_pulse = maxf(0.0, _pulse - delta * 3.0)
	if points > 0.0 and _idle > decay_delay:
		points = maxf(0.0, points - decay_per_second * delta)
		if points == 0.0:
			_recent.clear()
	queue_redraw()


func _draw() -> void:
	var current := rank()
	if current == 0:
		return
	var font := ThemeDB.fallback_font
	var color := COLORS[current]
	var origin := Vector2(size.x - 250.0, 190.0)
	var font_size := int(84.0 * (1.0 + 0.25 * _pulse))
	draw_string_outline(font, origin, RANKS[current], HORIZONTAL_ALIGNMENT_RIGHT, 220.0, font_size, 10, Color(0.03, 0.04, 0.06, 0.9))
	draw_string(font, origin, RANKS[current], HORIZONTAL_ALIGNMENT_RIGHT, 220.0, font_size, color)
	var within := fmod(points - 0.001, points_per_rank) / points_per_rank
	var bar := Rect2(origin + Vector2(40.0, 14.0), Vector2(180.0, 8.0))
	draw_rect(bar, Color(0.03, 0.04, 0.06, 0.8))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * within, bar.size.y)), color)
