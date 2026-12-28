extends AutoTurretBehavior

## Aims at the nearest ship of its side that needs to be healed, never at the one that carries the turret

func _is_target(body: Node) -> bool:
	var side = Groups.ENEMY if turret.shooter.is_in_group(Groups.ENEMY) else Groups.ALLY
	if body == turret.shooter or not body.is_in_group(side):
		return false
	var health_system = HealthSystem.get_health_system(body)
	return health_system != null and health_system.is_hurt()
