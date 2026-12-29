extends AbstractShipBehavior

class_name FleetShipBehavior

## A ship of the fleet: it keeps its place behind the mothership, wherever the mothership goes,
## and flies back to it when it is off, or when it is given another one (see AbstractWorld).
## When the mothership steps aside, it can also go straight on, keeping its place in a formation
## that moves on without a leader. Out of the formation, it just flies to its target position.
## On its own, far from the turrets of the fleet, it flies around the meteors (see MeteorDodger).

## How eagerly it goes back to its place: its extra speed for each pixel it is off
@export_range(0.1, 3.0, 0.05) var catch_up = 0.8
## Top speed while it flies to its place
@export_range(30.0, 600.0, 10.0, "or_greater") var catch_up_speed = 240.0
## Too far ahead while the fleet moves, it slows down to that part of the fleet's speed
## and lets its place come to it, rather than turning around
@export_range(0.0, 1.0, 0.05) var slowest_pace = 0.1
## Closer than that, it is in place
@export_range(5.0, 100.0, 1.0) var in_place_distance = 20.0

## A ship that joins from far away, even from ahead, flies back to the fleet until it is that close to its place
@export_range(0.0, 1000.0, 10.0) var joining_distance = 150.0

## Slower than that, the mothership is considered to be waiting
const LEADER_WAITING_SPEED = 5.0
## To park right on its place while the mothership waits, instead of getting there slower and slower
const PARKING_SPEED = 20.0

@onready var meteor_dodger: MeteorDodger = $MeteorDodger

## Who it follows, null when out of the formation, or when it goes straight on
var leader: AbstractShip = null
## On its way to the fleet, that it has just joined
var _joining = false
## Flying alone to its target position (see fly_alone_to)
var _alone = false
## Going straight on, without a leader (see go_straight)
var _going_straight = false
## Then, where its place is, and how fast it moves
var _place = Vector2.ZERO
var _pace = 0.0
## Its place, from the leader
var _offset = Vector2.ZERO
var _heading = Vector2.RIGHT
## How fast the ship must fly, in the formation or alone
var wanted_speed = 0.0

## Takes that place in the formation, the fleet heading that way
func follow(new_leader: AbstractShip, offset: Vector2, heading: Vector2):
	leader = new_leader
	_alone = false
	_going_straight = false
	_offset = offset
	_heading = heading
	_update()

## The ship was away from the fleet: it goes back to it, rather than waiting ahead for it to come
func join():
	_joining = true

## Leaves the formation for that point
func head_for(point: Vector2):
	leader = null
	_alone = false
	_going_straight = false
	target_position = point

## Leaves the formation for that point, at its normal speed, around the meteors on its way
func fly_alone_to(point: Vector2):
	head_for(point)
	_alone = true
	_update_alone()

## Goes on straight ahead without the leader: its place moves that way at that speed, for ever.
## A ship that was off its place still flies back to it.
func go_straight(heading: Vector2, pace: float):
	_place = _place_position() if is_following() else get_parent().global_position
	leader = null
	_alone = false
	_going_straight = true
	_heading = heading
	_pace = pace
	_update()

func is_following() -> bool:
	return is_instance_valid(leader)

func is_going_straight() -> bool:
	return _going_straight

## It has a place to keep, behind the leader or going straight on
func is_in_formation() -> bool:
	return is_following() or _going_straight

func is_flying_alone() -> bool:
	return _alone

func is_in_place() -> bool:
	return is_in_formation() and _to_place().length() < in_place_distance

func _place_position() -> Vector2:
	return _place if _going_straight else leader.global_position + _offset

## How fast its place moves
func _place_velocity() -> Vector2:
	return _heading * _pace if _going_straight else leader.velocity

func _to_place() -> Vector2:
	return _place_position() - get_parent().global_position

func _physics_process(delta):
	if _going_straight:
		_place += _place_velocity() * delta
	if is_in_formation():
		_update()
	elif _alone:
		_update_alone()

func _update():
	var ship: AbstractShip = get_parent()
	target_position = _place_position()
	var to_place = _to_place()
	if to_place.length() < joining_distance:
		_joining = false
	var place_velocity = _place_velocity()
	if place_velocity.length() < LEADER_WAITING_SPEED:
		wanted_speed = clampf(to_place.length() * catch_up, PARKING_SPEED, catch_up_speed)
		if to_place.length() < ship.position_tolerance:
			# Parked: it faces the route, like the mothership
			ship.rotation_target = _heading.angle()
		elif _joining:
			_fly_around_meteors(to_place.normalized() * wanted_speed)
		return
	var wanted = place_velocity + to_place * catch_up
	var too_slow = place_velocity.length() * slowest_pace - wanted.dot(_heading)
	if too_slow > 0.0 and not _joining:
		wanted += _heading * too_slow
	wanted = wanted.limit_length(catch_up_speed)
	if _joining:
		_fly_around_meteors(wanted)
	else:
		_fly_at(wanted)

func _update_alone():
	var ship: AbstractCivilianShip = get_parent()
	var to_target = target_position - ship.global_position
	_fly_around_meteors(to_target.limit_length(minf(ship.speed, to_target.length() * ship.ARRIVAL_PACE)))

func _fly_around_meteors(wanted: Vector2):
	_fly_at(meteor_dodger.steer(get_parent(), wanted))

func _fly_at(velocity: Vector2):
	var ship: AbstractShip = get_parent()
	wanted_speed = velocity.length()
	# Far enough ahead, so that the ship never gets there and brakes
	ship.movement_target = ship.global_position + velocity.normalized() * 100.0
