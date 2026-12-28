extends StrandedShips
class_name Castaways

## Ships met on the way, off the route, that the pilot may go and get: the fleet doesn't wait for them,
## and the ones not found are left behind.
## Put them far from where the enemies show up (test_castaways.gd checks it). They drift where they are,
## or circle around this node, for instance with a DeadPlanet in it.

## How fast the ships circle around this node, each at its distance from it in the scene. 0: they drift in place.
## Never faster than the ships themselves. Negative: counterclockwise.
@export_range(-45.0, 45.0, 1.0) var orbit_speed = 0.0

## Dialogues that introduce them at the start of the sector: one is picked at random.
## "{side}" is where they are from the route, "port" or "starboard".
@export var intros: DialoguePool

## Distance of each orbiting ship to the center
var _orbits: Dictionary[Node2D, float] = {}

func begin(world: AbstractWorld, heading: Vector2):
	super(world, heading)
	if orbit_speed != 0.0:
		for ship in stranded():
			_orbits[ship] = ship.position.length()
		_follow_orbits()

## The dialogue that introduces them, "" if there is none
func intro() -> String:
	if intros == null or stranded().is_empty():
		return ""
	var across = _world.route_heading.cross(global_position - _world.mother_ship.global_position)
	return intros.pick().format({"side": "starboard" if across > 0.0 else "port"})

func _physics_process(delta):
	if _world == null:
		return
	_follow_orbits()
	# Not before the player has control
	if _world.started and _world.mother_ship != null:
		_look_for_pilot(delta)

## The whole orbit, for the ones that circle around
func footprints() -> Array:
	if _orbits.is_empty():
		return super()
	return [{"center": global_position, "radius": _orbits.values().max()}]

## Nobody goes back to guard the rear: the fleet is on its way, that ship would be left alone behind
func rescue(ship: AbstractCivilianShip, _guarded := false, quiet := false):
	_orbits.erase(ship)
	super(ship, false, quiet)

## Each ship heads for a point of its orbit a bit ahead of it, just far enough to fly at the right speed
func _follow_orbits():
	for ship in _orbits:
		var radius = _orbits[ship]
		var lead = orbit_speed / AbstractCivilianShip.ARRIVAL_PACE / radius
		var angle = global_position.angle_to_point(ship.global_position) + lead
		ship.behavior.head_for(global_position + Vector2.from_angle(angle) * radius)
