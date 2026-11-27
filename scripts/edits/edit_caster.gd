class_name EditCaster
extends Node

# Lança Edições de Realidade (GDD 4.2) a partir dos slots do herói. Valida tier,
# Confiança e recarga, desconta o custo, aplica o estilo da edição por alguns
# segundos (depois volta ao estilo da camada atual) e chama RealityEdit.execute.

signal edit_cast(edit: RealityEdit)
signal edit_failed(edit: RealityEdit, reason: String)
signal selection_changed(index: int)

@export var slots: Array[RealityEdit] = []

var selected: int = 0
var _cooldowns: Dictionary[StringName, float] = {}
var _durations: Dictionary[StringName, float] = {}
var _style_serial: int = 0

@onready var _player := get_parent() as PlayerController


func _physics_process(delta: float) -> void:
	for key: StringName in _cooldowns.keys():
		_cooldowns[key] = maxf(0.0, _cooldowns[key] - delta)


func cooldown_ratio(edit: RealityEdit) -> float:
	var duration: float = _durations.get(edit.id, edit.cooldown)
	if duration <= 0.0:
		return 0.0
	return _cooldowns.get(edit.id, 0.0) / duration


func is_unlocked(edit: RealityEdit) -> bool:
	return Trust.get_tier() >= edit.min_tier


func cycle(step: int) -> void:
	if slots.is_empty():
		return
	selected = posmod(selected + step, slots.size())
	selection_changed.emit(selected)


func try_cast() -> bool:
	if slots.is_empty() or _player.paste_aim != null:
		return false
	var edit := slots[selected]
	if not is_unlocked(edit):
		edit_failed.emit(edit, "Confiança insuficiente")
		return false
	if _cooldowns.get(edit.id, 0.0) > 0.0:
		edit_failed.emit(edit, "Recarregando")
		return false
	if Trust.value < edit.trust_cost:
		edit_failed.emit(edit, "Confiança insuficiente")
		return false
	if not edit.can_execute(_player):
		return false
	edit.begin_cast(_player, _finish_cast.bind(edit))
	return true


func _finish_cast(duration: float, edit: RealityEdit) -> void:
	_durations[edit.id] = duration
	_cooldowns[edit.id] = duration
	Trust.add(-edit.trust_cost, &"edit")
	if _player.combo_count > 0:
		Trust.add(Trust.rules.edit_in_combo_bonus, &"edit_combo")
	_apply_style(edit)
	edit_cast.emit(edit)


func _apply_style(edit: RealityEdit) -> void:
	if not edit.style:
		return
	_style_serial += 1
	var serial := _style_serial
	var layer := Dimension.layer
	Dimension.set_style(edit.style)
	await get_tree().create_timer(edit.style_duration, false).timeout
	if serial == _style_serial and Dimension.layer == layer:
		Dimension.set_style(Dimension.layer_style(layer))
