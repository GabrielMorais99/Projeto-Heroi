extends Node

# Controle central do tempo. Hitstop é um pulso curto; slowmo é um estado
# contínuo (ex.: seletor de dimensões). O hitstop nunca acelera o tempo além do
# slowmo ativo, e ao terminar volta para a escala do slowmo, não para 1.

var _timer := Timer.new()
var _base_scale: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_timer.one_shot = true
	_timer.ignore_time_scale = true
	add_child(_timer)
	_timer.timeout.connect(_restore_time)


func hitstop(duration: float, scale: float = 0.0) -> void:
	if duration <= 0.0:
		return
	Engine.time_scale = minf(Engine.time_scale, clampf(scale, 0.0, 1.0))
	_timer.start(maxf(duration, _timer.time_left))


func set_slowmo(scale: float) -> void:
	_base_scale = clampf(scale, 0.01, 1.0)
	if _timer.is_stopped():
		Engine.time_scale = _base_scale


func clear_slowmo() -> void:
	_base_scale = 1.0
	if _timer.is_stopped():
		Engine.time_scale = 1.0


func _restore_time() -> void:
	Engine.time_scale = _base_scale


func _exit_tree() -> void:
	Engine.time_scale = 1.0
