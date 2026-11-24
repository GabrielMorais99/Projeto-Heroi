class_name Hurtbox
extends Area3D

signal hit_received(hit: HitData)

var accepts_hit: Callable


func receive_hit(hit: HitData) -> bool:
	if accepts_hit.is_valid() and not accepts_hit.call():
		return false
	hit_received.emit(hit)
	return true
