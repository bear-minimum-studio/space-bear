@tool
extends Area2D
class_name AbstractTurret

## Whose side a turret is on
enum Allegiance { ENEMY, ALLY }

@export var turret_allegiance: Allegiance = Allegiance.ENEMY
## What the player reads in the upgrade menu, for one of them
@export var display_name = "Turret"

@export_range(0, PI, PI/32) var rotation_range: float = PI
@export_range(0.1,10.0,0.1,"or_greater") var rotation_speed = 5.0
## Useful for precision turrets. Ignores rotation speed completely.
@export var instant_rotation = false

@export_range(0.1,50.0) var shots_per_second = 5.0
@onready var shooting_speed = 1.0 / shots_per_second
var _reloading = false

## How far the turret looks for targets: the radius of its CollisionShape2D.
## Only for the turrets that aim on their own, the others have no such shape.
@export_range(0.0, 500.0, 10.0, "or_greater") var turret_range: float = 250.0:
	set(new_turret_range):
		turret_range = new_turret_range
		_update_range()

@onready var nozzle = $Nozzle
@onready var default_rotation = rotation
@onready var rotation_target: float = default_rotation

var shooter : PhysicsBody2D = null
## What it aims at, for the weapons that follow it. Null when nothing aims for it, as for the pilot's.
var target: PhysicsBody2D = null

func _ready():
	_update_range()

func _update_range():
	var range_shape = get_node_or_null("CollisionShape2D")
	if range_shape != null:
		range_shape.shape.radius = turret_range

# Clamps given angle to angle range:
#   min : default_rotation - rotation_range
#   max : default_rotation + rotation_range
func _clamp_to_angle_range(angle: float) -> float:
	var clamped_angle = Helpers.angle_to_trigonometry_range(angle - default_rotation)
	clamped_angle = clamp(clamped_angle, -rotation_range, rotation_range) + default_rotation
	return clamped_angle

# Checks if given angle is in angle range:
#   min : default_rotation - rotation_range
#   max : default_rotation + rotation_range
func _is_in_angle_range(angle: float) -> bool:
	var clamped_angle = Helpers.angle_to_trigonometry_range(angle - default_rotation)
	return -rotation_range <= clamped_angle and clamped_angle <= rotation_range

# Computes the angle needed for the turret to align with the given target
func _compute_shooting_direction(shoot_target: PhysicsBody2D) -> float:
	var direction_to_target = (shoot_target.global_position - global_position).normalized()
	var correction = _compute_shooting_correction(shoot_target)
	var shooting_direction = direction_to_target + correction
	return shooting_direction.angle() - shooter.global_rotation

# Computes the correction vector to add to the shooting_direction to compensate
# for the shooter and the target velocity
# Overload based on how the turrets shoots
func _compute_shooting_correction(_shoot_target: PhysicsBody2D) -> Vector2:
	return Vector2.ZERO

func _physics_process(delta):
	if Engine.is_editor_hint():
		return

	if instant_rotation:
		rotation = rotation_target
	else:
		rotation = lerp_angle(rotation, _clamp_to_angle_range(rotation_target), rotation_speed * delta)

## The health each shot takes, or gives back for the turrets that heal. Override it with the weapon.
func shot_power() -> int:
	return 0

## The same on a shield, for the weapons that hurt them more
func shot_power_on_shields() -> int:
	return shot_power()

## It repairs its side instead of hurting the other one
func is_healing() -> bool:
	return false

# Overload with shooting behavior
func _on_shoot():
	pass

func init(new_shooter: PhysicsBody2D) -> void:
	shooter = new_shooter

func shoot():
	if _reloading:
		return
	# It may have changed target since the last physics frame
	if instant_rotation:
		rotation = rotation_target

	_on_shoot()

	_reloading = true
	await get_tree().create_timer(shooting_speed).timeout
	_reloading = false
