class_name CinematicShot
extends Resource

enum Transition { CUT, BLEND }
enum Space { WORLD, HERO }

@export_range(0.01, 60, 0.01, "or_greater") var duration: float = 1.0
@export var transition: Transition = Transition.CUT
@export_range(0, 10, 0.01, "or_greater") var blend_time: float = 0.4
@export var rail_space: Space = Space.WORLD
@export var rail_from: Vector3
@export var rail_to: Vector3
@export var look_space: Space = Space.WORLD
@export var look_from: Vector3
@export var look_to: Vector3
@export_range(1, 179) var fov_from: float = 50.0
@export_range(1, 179) var fov_to: float = 50.0
@export var ease_in_out: bool = true
@export var hero_walk: bool
@export var hero_from: Vector3
@export var hero_to: Vector3
@export var card: CinematicCard
