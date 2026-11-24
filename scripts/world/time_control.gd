extends Node

var _timer := Timer.new()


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


func _restore_time() -> void:
	Engine.time_scale = 1.0


func _exit_tree() -> void:
	_restore_time()
