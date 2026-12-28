extends AutoTurretBehavior

## Aims at the nearest ship that needs to be healed, never at the one that carries the turret

func _is_target(body: Node) -> bool:
	if body == turret.shooter or not body.is_in_group(Groups.ALLY):
		return false
	var health_system = HealthSystem.get_health_system(body)
	return health_system != null and health_system.is_hurt()
