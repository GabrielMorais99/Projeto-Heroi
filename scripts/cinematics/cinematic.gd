class_name Cinematic
extends Resource

@export var shots: Array[CinematicShot] = []
@export_range(0, 10, 0.01, "or_greater") var fade_in: float = 0.0
@export_range(0, 0.45, 0.01) var letterbox: float = 0.0
@export var skippable: bool = true
