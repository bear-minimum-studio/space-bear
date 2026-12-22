extends AbstractShipBehavior

class_name FleetShipBehavior

## A ship of the fleet: it keeps its place behind the mothership, wherever the mothership goes,
## and flies back to it when it is off, or when it is given another one (see AbstractWorld).
## Out of the formation, it just flies to its target position.

## How eagerly it goes back to its place: its extra speed for each pixel it is off
@export_range(0.1, 3.0, 0.05) var catch_up = 0.8
## Top speed while it flies to its place
@export_range(30.0, 600.0, 10.0, "or_greater") var catch_up_speed = 240.0
## Too far ahead while the fleet moves, it slows down to that part of the fleet's speed
## and lets its place come to it, rather than turning around
@export_range(0.0, 1.0, 0.05) var slowest_pace = 0.1
## Closer than that, it is in place
@export_range(5.0, 100.0, 1.0) var in_place_distance = 20.0

## Slower than that, the mothership is considered to be waiting
const LEADER_WAITING_SPEED = 5.0
## To park right on its place while the mothership waits, instead of getting there slower and slower
const PARKING_SPEED = 20.0

## Who it follows, null when out of the formation
var leader: AbstractShip = null
## Its place, from the leader
var _offset = Vector2.ZERO
var _heading = Vector2.RIGHT
## How fast the ship must fly to be at its place
var formation_speed = 0.0

## Takes that place in the formation, the fleet heading that way
func follow(new_leader: AbstractShip, offset: Vector2, heading: Vector2):
	leader = new_leader
	_offset = offset
	_heading = heading
	_update()

## Leaves the formation for that point
func head_for(point: Vector2):
	leader = null
	target_position = point

func is_following() -> bool:
	return is_instance_valid(leader)

func is_in_place() -> bool:
	return is_following() and _to_place().length() < in_place_distance

func _to_place() -> Vector2:
	return leader.global_position + _offset - get_parent().global_position

func _physics_process(_delta):
	if is_following():
		_update()

func _update():
	var ship: AbstractShip = get_parent()
	target_position = leader.global_position + _offset
	var to_place = _to_place()
	if leader.velocity.length() < LEADER_WAITING_SPEED:
		formation_speed = clampf(to_place.length() * catch_up, PARKING_SPEED, catch_up_speed)
		if to_place.length() < ship.position_tolerance:
			# Parked: it faces the route, like the mothership
			ship.rotation_target = _heading.angle()
		return
	var wanted = leader.velocity + to_place * catch_up
	var too_slow = leader.velocity.length() * slowest_pace - wanted.dot(_heading)
	if too_slow > 0.0:
		wanted += _heading * too_slow
	formation_speed = minf(wanted.length(), catch_up_speed)
	# Far enough ahead, so that the ship never gets there and brakes
	ship.movement_target = ship.global_position + wanted.normalized() * 100.0
