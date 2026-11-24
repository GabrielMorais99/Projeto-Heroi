class_name InvertEdit
extends RealityEdit

# Inverter: inimigos num cone à frente (no 2D, uma faixa ao longo do plano) caem
# para cima até um teto invisível; ao acabar, despencam e tomam dano de queda.

@export var reach: float = 6.0
@export_range(0.0, 180.0) var cone_degrees: float = 70.0
@export var strip_half_height: float = 3.0
@export var duration: float = 1.5
@export var fall_damage: float = 8.0


func execute(caster: PlayerController) -> void:
	var forward := caster.facing_direction
	forward.y = 0.0
	forward = forward.normalized()
	var half_cone := deg_to_rad(cone_degrees) * 0.5
	for target in targets_in_radius(caster, reach):
		var offset := target.body.global_position - caster.global_position
		var flat := Vector3(offset.x, 0.0, offset.z)
		if Dimension.is_2d():
			if flat.dot(forward) < 0.0 or absf(offset.y) > strip_half_height:
				continue
		elif not flat.is_zero_approx() and forward.angle_to(flat.normalized()) > half_cone:
			continue
		target.invert(duration, fall_damage)
