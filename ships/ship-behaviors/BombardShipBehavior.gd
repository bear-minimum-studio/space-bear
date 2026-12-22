extends TargetShipBehavior

class_name BombardShipBehavior

## Bombards the fleet from a distance: flies to the nearest ally, then circles around the fleet,
## moving along with it. It backs away from any ship of the fleet that comes closer than its distance,
## not only from the one it chases. It stands its ground against the pilot, who can come and get it.

## How fast it circles around the fleet, in proportion of the speed of the ship
@export_range(0.0, 1.0, 0.05) var circling_pace = 0.5
## How eagerly it goes back to its distance: its extra speed for each pixel it is off
@export_range(0.1, 3.0, 0.05) var correction = 0.6
## Its distance varies by up to that proportion from an enemy to the other, so that they don't line up
@export_range(0.0, 0.5, 0.01) var distance_variation = 0.1

## How fast the ship must fly
var flight_speed = 0.0
## Each one picks its side, so that a wave spreads around the fleet
var _side = 1.0 if randf() < 0.5 else -1.0
@onready var _distance_ratio = 1.0 + randf_range(-distance_variation, distance_variation)

## Replaces the straight flight to a point near the target
func _process(_delta):
	pass

func _physics_process(_delta):
	var ship: AbstractShip = get_parent()
	var allies = get_tree().get_nodes_in_group(Groups.ALLY)
	# The nearest one at any time: far enough from it is far enough from the whole fleet
	var nearest = Helpers.find_nearest_node(ship, allies)
	if nearest == null:
		target_position = ship.global_position
		return
	var distance = distance_to_target * _distance_ratio
	var nearest_of_fleet = Helpers.find_nearest_node(ship, allies.filter(func(ally): return not ally is Player))
	if nearest_of_fleet != null and ship.global_position.distance_to(nearest_of_fleet.global_position) < distance:
		nearest = nearest_of_fleet
	target = nearest

	var to_target = target.global_position - ship.global_position
	var toward = to_target.normalized()
	var too_far = to_target.length() - distance
	var wanted = toward.orthogonal() * _side * ship.speed * circling_pace
	if target is Player:
		too_far = maxf(too_far, 0.0)
	else:
		wanted += Helpers.get_velocity(target)
	wanted += toward * too_far * correction
	flight_speed = minf(wanted.length(), ship.speed)
	# Far enough ahead, so that the ship never gets there and brakes
	target_position = ship.global_position + wanted.normalized() * 100.0
