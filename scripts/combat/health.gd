class_name Health
extends Node

signal changed(current: float, max_health: float)
signal died

@export var max_health: float = 100.0
var current: float


func _ready() -> void:
	restore()


func restore() -> void:
	current = max_health
	changed.emit(current, max_health)


func damage(amount: float) -> void:
	if is_dead() or amount <= 0.0:
		return
	current = maxf(0.0, current - amount)
	changed.emit(current, max_health)
	if is_dead():
		died.emit()


func heal(amount: float) -> void:
	if is_dead() or amount <= 0.0:
		return
	current = minf(max_health, current + amount)
	changed.emit(current, max_health)


func is_dead() -> bool:
	return current <= 0.0
