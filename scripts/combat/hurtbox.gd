class_name Hurtbox
extends Area3D

signal hit_received(hit: HitData)

# Camada de dimensão do dono (ADR-004): só golpes da mesma camada conectam.
var layer: int = 0
# Opcional. Recebe o HitData se aceitar um argumento; devolve false para ignorar o golpe.
var accepts_hit: Callable


func receive_hit(hit: HitData) -> bool:
	if hit.layer != layer:
		return false
	if accepts_hit.is_valid():
		var accepted: bool = accepts_hit.call(hit) if accepts_hit.get_argument_count() >= 1 else accepts_hit.call()
		if not accepted:
			return false
	hit_received.emit(hit)
	return true
