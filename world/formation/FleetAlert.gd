extends Node
class_name FleetAlert

## Watches for enemies: the fleet travels in a loose formation, and closes ranks when some come near it.
## It spreads out again once they have been gone for a while (see AbstractWorld).

signal alert_changed(on_alert: bool)

## An enemy this close to any ship of the fleet raises the alert:
## far enough for the ships to close ranks before it shoots
@export_range(200.0, 2000.0, 50.0, "or_greater") var alert_distance = 900.0
## Seconds without any enemy near before the fleet spreads out again
@export_range(0.0, 20.0, 0.5) var calm_delay = 4.0

var on_alert = false
var _calm_time = 0.0

func _physics_process(delta):
	if _is_enemy_near():
		_calm_time = 0.0
		_set_alert(true)
	elif on_alert:
		_calm_time += delta
		if _calm_time >= calm_delay:
			_set_alert(false)

func _set_alert(value: bool):
	if on_alert == value:
		return
	on_alert = value
	alert_changed.emit(on_alert)

func _is_enemy_near() -> bool:
	var ships = get_tree().get_nodes_in_group(Groups.FLOCK)
	return get_tree().get_nodes_in_group(Groups.ENEMY).any(func(enemy):
		return ships.any(func(ship):
			return enemy.global_position.distance_squared_to(ship.global_position) < alert_distance * alert_distance))
