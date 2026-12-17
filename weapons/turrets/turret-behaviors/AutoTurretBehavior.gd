extends "res://weapons/turrets/turret-behaviors/AbstractTurretBehavior.gd"

const turret_target_mapping = {
	Allegiance.Allegiance.ENEMY: "ally",
	Allegiance.Allegiance.ALLY: "enemy"
}

## Ally turrets also break up the asteroids drifting toward the fleet
const DRIFTING_ASTEROIDS_GROUP = "drifting-asteroids"

var shoot_target : PhysicsBody2D = null

func _process(delta):
	super._process(delta)
	_set_rotation_target()
	if is_instance_valid(shoot_target) and turret._is_in_angle_range(turret.rotation_target):
		turret.shoot()

func _set_target():
	if turret.shooter == null:
		push_warning("AbstractTurretBehavior has no shooter")
		return
	
	# Keeps its target while it is in range and still one (a mined asteroid no longer is)
	if is_instance_valid(shoot_target) and _is_target(shoot_target) \
			and turret.shooter.global_position.distance_to(shoot_target.global_position) < turret.turret_range:
		return
	
	var bodies: Array[Node2D] = turret.get_overlapping_bodies()
	var potential_targets = bodies.filter(_is_target)
	shoot_target = Helpers.find_nearest_node(turret.shooter, potential_targets)
	
func _is_target(body: Node) -> bool:
	if body.is_in_group(turret_target_mapping[turret.turret_allegiance]):
		return true
	return turret.turret_allegiance == Allegiance.Allegiance.ALLY and body.is_in_group(DRIFTING_ASTEROIDS_GROUP)

func _set_rotation_target():
	if turret == null:
		push_warning("AbstractTurretBehavior has no turret")
		return
	
	if turret.shooter == null:
		push_warning("AbstractTurretBehavior's turret has no shooter")
		return
	
	_set_target()
	if shoot_target == null:
		turret.rotation_target = turret.default_rotation
		return
	
	turret.rotation_target = turret._compute_shooting_direction(shoot_target)
