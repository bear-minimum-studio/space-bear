extends AbstractTurretBehavior
class_name AutoTurretBehavior

const turret_target_mapping = {
	AbstractTurret.Allegiance.ENEMY: Groups.ALLY,
	AbstractTurret.Allegiance.ALLY: Groups.ENEMY
}

var shoot_target : PhysicsBody2D = null

func _process(_delta):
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
	
	var potential_targets = turret.get_overlapping_bodies().filter(_is_target)
	shoot_target = Helpers.find_nearest_node(turret.shooter, potential_targets)
	
## Who it shoots at, among the bodies in range. Override it to aim at something else.
## Ally turrets also break up the asteroids drifting toward the fleet
func _is_target(body: Node) -> bool:
	if body.is_in_group(turret_target_mapping[turret.turret_allegiance]):
		return true
	return turret.turret_allegiance == AbstractTurret.Allegiance.ALLY and body.is_in_group(Groups.DRIFTING_ASTEROIDS)

func _set_rotation_target():
	if turret == null:
		push_warning("AbstractTurretBehavior has no turret")
		return
	
	if turret.shooter == null:
		push_warning("AbstractTurretBehavior's turret has no shooter")
		return
	
	_set_target()
	turret.target = shoot_target
	if shoot_target == null:
		turret.rotation_target = turret.default_rotation
		return
	
	turret.rotation_target = turret._compute_shooting_direction(shoot_target)
