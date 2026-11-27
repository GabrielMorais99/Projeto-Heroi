class_name MarkEdit
extends RealityEdit

@export var return_cooldown: float = 1.0


func display_label(caster: PlayerController) -> String:
	return "Retorno" if is_instance_valid(caster.mark_marker) else display_name


func cooldown_for(caster: PlayerController) -> float:
	return return_cooldown if is_instance_valid(caster.mark_marker) else cooldown


func can_execute(caster: PlayerController) -> bool:
	return not is_instance_valid(caster.mark_marker) or _destination(caster).is_finite()


func _destination(caster: PlayerController) -> Vector3:
	return TeleportSpace.destination(caster, caster.mark_position, caster.global_position)


func execute(caster: PlayerController) -> void:
	if not is_instance_valid(caster.mark_marker):
		caster.mark_position = caster.global_position
		caster.mark_layer = Dimension.layer
		caster.mark_marker = TeleportMarker.new()
		caster.get_tree().current_scene.add_child(caster.mark_marker)
		caster.mark_marker.setup(false)
		caster.mark_marker.global_position = TeleportSpace.floor_below(caster, caster.mark_position) + Vector3.UP * 0.025
		return
	var spot := _destination(caster)
	if spot.is_finite():
		caster.dashed.emit()
		TeleportSpace.move(caster, spot)
		caster.dash_ended.emit()
		caster.clear_mark()
