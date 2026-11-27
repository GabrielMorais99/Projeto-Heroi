class_name EditCaster
extends Node

# Lança Edições de Realidade (GDD 4.2) a partir dos slots do herói. Valida tier,
# Confiança e recarga, desconta o custo, aplica o estilo da edição por alguns
# segundos (depois volta ao estilo da camada atual) e chama RealityEdit.execute.

signal edit_cast(edit: RealityEdit)
signal edit_failed(edit: RealityEdit, reason: String)
signal selection_changed(index: int)
signal quick_changed

const QUICK_COUNT: int = 4

@export var slots: Array[RealityEdit] = []
## Atalhos 1–4: índice em `slots` de cada um (lançam direto, sem roda).
## Padrão: Teleporte, Antigravidade, Parar o Tempo, Tele Push.
@export var quick_slots: Array[int] = [4, 1, 0, 3]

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


func cooldown_left(edit: RealityEdit) -> float:
	return _cooldowns.get(edit.id, 0.0)


func quick_edit(quick: int) -> RealityEdit:
	if quick < 0 or quick >= quick_slots.size():
		return null
	var index := quick_slots[quick]
	return slots[index] if index >= 0 and index < slots.size() else null


## Põe o poder `slot_index` no atalho `quick`; se ele já estava noutro atalho, os dois trocam.
func assign_quick(quick: int, slot_index: int) -> void:
	if quick < 0 or quick >= quick_slots.size() or slot_index < 0 or slot_index >= slots.size():
		return
	var previous := quick_slots.find(slot_index)
	if previous >= 0 and previous != quick:
		quick_slots[previous] = quick_slots[quick]
	quick_slots[quick] = slot_index
	quick_changed.emit()


func quick_of(slot_index: int) -> int:
	return quick_slots.find(slot_index)


func is_unlocked(edit: RealityEdit) -> bool:
	return Trust.get_tier() >= edit.min_tier


func cycle(step: int) -> void:
	if slots.is_empty():
		return
	selected = posmod(selected + step, slots.size())
	selection_changed.emit(selected)


func try_cast() -> bool:
	if slots.is_empty():
		return false
	return try_cast_edit(slots[selected])


func try_cast_edit(edit: RealityEdit) -> bool:
	if edit == null or _player.paste_aim != null:
		return false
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
	if not edit.style and edit.style_cycle.is_empty():
		return
	_style_serial += 1
	var serial := _style_serial
	var layer := Dimension.layer
	if edit.style_cycle.is_empty():
		Dimension.set_style(edit.style)
		await get_tree().create_timer(edit.style_duration, false).timeout
	else:
		# Efeito colorido que pisca por vários filtros, sem repetir o mesmo duas vezes seguidas.
		var order := edit.style_cycle.duplicate()
		order.shuffle()
		var left := edit.style_duration
		var index := 0
		while left > 0.0:
			Dimension.set_style(order[index % order.size()], false)
			index += 1
			var step := minf(edit.style_cycle_step, left)
			left -= step
			await get_tree().create_timer(step, false).timeout
			if serial != _style_serial or Dimension.layer != layer:
				return
	if serial == _style_serial and Dimension.layer == layer:
		Dimension.set_style(Dimension.layer_style(layer))
