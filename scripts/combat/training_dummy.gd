class_name TrainingDummy
extends CharacterBody3D

const MIN_PLAYER_DISTANCE: float = 1.2

@export var gravity: float = 28.0
@export var ground_deceleration: float = 32.0
@export var flash_material: Material

@onready var _body: MeshInstance3D = $Body
@onready var _hurtbox: Hurtbox = $Hurtbox
@onready var _counter: Label3D = $Combo

var _hitstun_left: float = 0.0
var _flash_left: float = 0.0
var _combo_left: float = 0.0
var _combo: int = 0
var _on_plane: bool = false


func _ready() -> void:
	_hurtbox.hit_received.connect(_on_hit_received)
	Dimension.dimension_changed.connect(_on_dimension_changed)
	_on_dimension_changed(Dimension.mode)


func _on_hit_received(hit: HitData) -> void:
	velocity = hit.knockback_world
	_hitstun_left = hit.hitstun
	_flash_left = 0.08
	_body.material_override = flash_material
	_combo += 1
	_combo_left = 1.0
	_counter.text = str(_combo)


func _physics_process(delta: float) -> void:
	if not is_on_floor() or velocity.y > 0.0:
		velocity.y -= gravity * delta
	elif _hitstun_left <= 0.0:
		var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, ground_deceleration * delta)
		velocity.x = horizontal.x
		velocity.z = horizontal.z
	_hitstun_left = maxf(0.0, _hitstun_left - delta)
	if _on_plane:
		_constrain_velocity()
	move_and_slide()
	if _on_plane:
		global_position = Dimension.project_to_plane(global_position)

	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		if _flash_left == 0.0:
			_body.material_override = null
	if _combo_left > 0.0:
		_combo_left = maxf(0.0, _combo_left - delta)
		if _combo_left == 0.0:
			_combo = 0
			_counter.text = ""


func _on_dimension_changed(new_mode: Dimension.Mode) -> void:
	var projected := Dimension.project_to_plane(global_position)
	_on_plane = new_mode == Dimension.Mode.TWO_D and global_position.distance_to(projected) <= 6.0
	_hurtbox.monitorable = new_mode == Dimension.Mode.THREE_D or _on_plane
	if _on_plane:
		var player := get_tree().get_first_node_in_group(&"player") as PlayerController
		if player:
			var axis := Dimension.plane_axis
			var along := (projected - player.global_position).dot(axis)
			if absf(along) < MIN_PLAYER_DISTANCE:
				var side := signf(along)
				if side == 0.0:
					side = -1.0 if player.facing_direction.dot(axis) < 0.0 else 1.0
				projected += axis * (side * MIN_PLAYER_DISTANCE - along)
		global_position = projected
		_constrain_velocity()
		reset_physics_interpolation()


func _constrain_velocity() -> void:
	velocity = Dimension.plane_axis * velocity.dot(Dimension.plane_axis) + Vector3.UP * velocity.y
