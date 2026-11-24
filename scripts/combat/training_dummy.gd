class_name TrainingDummy
extends CharacterBody3D

@export var gravity: float = 28.0
@export var ground_deceleration: float = 32.0
@export var flash_material: Material

@onready var _plane: PlaneLock = $PlaneLock
@onready var _body: MeshInstance3D = $Body
@onready var _hurtbox: Hurtbox = $Hurtbox
@onready var _counter: Label3D = $Combo
@onready var _edit: EditTarget = $EditTarget

var _hitstun_left: float = 0.0
var _flash_left: float = 0.0
var _combo_left: float = 0.0
var _combo: int = 0


func _ready() -> void:
	_hurtbox.hit_received.connect(_on_hit_received)
	_edit.released.connect(_on_edit_released)


func is_stunned() -> bool:
	return _hitstun_left > 0.0 or not is_on_floor()


func _on_edit_released(knockback: Vector3, hitstun: float) -> void:
	if not knockback.is_zero_approx():
		velocity = knockback
		_hitstun_left = hitstun


func _on_hit_received(hit: HitData) -> void:
	if _edit.frozen:
		_edit.store_hit(hit)
	else:
		velocity = hit.knockback_world
		_hitstun_left = hit.hitstun
	_flash_left = 0.08
	_body.material_override = flash_material
	_combo += 1
	_combo_left = 1.0
	_counter.text = str(_combo)


func _physics_process(delta: float) -> void:
	if delta <= 0.0 or _edit.frozen:
		return
	if not is_on_floor() or velocity.y > 0.0 or _edit.gravity_scale < 0.0:
		velocity = _edit.apply_gravity(velocity, gravity, delta)
	elif _hitstun_left <= 0.0:
		var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3.ZERO, ground_deceleration * delta)
		velocity.x = horizontal.x
		velocity.z = horizontal.z
	_hitstun_left = maxf(0.0, _hitstun_left - delta)
	velocity = _plane.constrain_velocity(velocity)
	move_and_slide()
	_plane.correct_drift()
	if _edit.consume_fall_damage() > 0.0:
		_flash_left = 0.12
		_body.material_override = flash_material

	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		if _flash_left == 0.0:
			_body.material_override = null
	if _combo_left > 0.0:
		_combo_left = maxf(0.0, _combo_left - delta)
		if _combo_left == 0.0:
			_combo = 0
			_counter.text = ""
