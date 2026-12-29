extends Node
class_name MeteorDodger

## Steers a ship that flies on its own around the drifting asteroids: it goes past them, or slows down
## to let them go by, staying as close as it can to where it wanted to go.
## A big shield may be too wide for the gaps of a dense shower: it then takes the way with the least trouble.

## It looks at where the meteors will be up to that long from now
@export_range(1.0, 15.0, 0.5, "suffix:s") var lookahead = 6.0
## Room left between the ship (its shield included) and a meteor
@export_range(0.0, 200.0, 5.0) var clearance = 30.0
## It picks its way again that often
@export_range(0.05, 1.0, 0.05, "suffix:s") var reaction_time = 0.15
## Higher: it keeps the way it has picked, rather than hesitating between two of them
@export_range(0.0, 1.0, 0.05) var steadiness = 0.3

## The ways it considers: directions all around, each at these parts of its speed
const DIRECTIONS = 24
const PACES = [1.0, 0.5, 0.05]
## Risking a crash is worse than any detour
const CRASH_COST = 4.0
## While dodging, it needs that much more room before it goes back to its way: it doesn't flicker between both
const BACK_ON_COURSE_ROOM = 15.0

var _dodging = false
## The way it has picked, compared to the wanted one: turned and scaled by that
var _turn = 0.0
var _pace = 1.0
var _wait = 0.0

func _physics_process(delta):
	_wait -= delta

## The velocity to fly at, for a ship that would like to fly at `wanted`
func steer(ship: AbstractCivilianShip, wanted: Vector2) -> Vector2:
	if _wait <= 0.0 and not wanted.is_zero_approx():
		_wait = reaction_time
		_pick_way(ship, wanted)
	return wanted.rotated(_turn) * _pace

func _pick_way(ship: AbstractCivilianShip, wanted: Vector2):
	var meteors = _meteors_around(ship, wanted.length())
	var previous = Vector2.from_angle(_turn) * _pace
	var was_dodging = _dodging
	_turn = 0.0
	_pace = 1.0
	_dodging = _risk(meteors, wanted, BACK_ON_COURSE_ROOM if was_dodging else 0.0) > 0.0
	if not _dodging:
		return
	var best = INF
	for i in DIRECTIONS:
		var turn = i * TAU / DIRECTIONS
		for pace in PACES:
			var way = Vector2.from_angle(turn) * pace
			var cost = way.distance_to(Vector2.RIGHT) + _risk(meteors, wanted.rotated(turn) * pace, 0.0)
			if was_dodging:
				cost += steadiness * way.distance_to(previous)
			if cost < best:
				best = cost
				_turn = turn
				_pace = pace

## The meteors that can meet the ship in time: {offset, velocity, reach}
func _meteors_around(ship: AbstractCivilianShip, speed: float) -> Array[Dictionary]:
	var meteors: Array[Dictionary] = []
	var ship_radius = ship.impact_radius()
	for asteroid in get_tree().get_nodes_in_group(Groups.DRIFTING_ASTEROIDS):
		var offset = asteroid.global_position - ship.global_position
		var reach = ship_radius + asteroid.radius() + clearance
		if offset.length() < reach + (speed + asteroid.linear_velocity.length()) * lookahead:
			meteors.append({"offset": offset, "velocity": asteroid.linear_velocity, "reach": reach})
	return meteors

## 0 when that velocity keeps clear of every meteor. Otherwise, the closer and the sooner they pass, the higher.
func _risk(meteors: Array[Dictionary], velocity: Vector2, extra_room: float) -> float:
	var risk = 0.0
	for meteor in meteors:
		var relative = meteor.velocity - velocity
		var time = clampf(-meteor.offset.dot(relative) / maxf(relative.length_squared(), 0.01), 0.0, lookahead)
		var closeness = 1.0 - (meteor.offset + relative * time).length() / (meteor.reach + extra_room)
		if closeness > 0.0:
			risk = maxf(risk, CRASH_COST * (1.0 + closeness) * (2.0 - time / lookahead))
	return risk
