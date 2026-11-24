class_name Hurtbox
extends Area3D

signal hit_received(hit: HitData)


func receive_hit(hit: HitData) -> void:
	hit_received.emit(hit)
