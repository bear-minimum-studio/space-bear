extends StrandedShips
class_name FleetRegroup

## The fleet came out of the jump scattered. The ships already in the Flock are with the mothership:
## they start at their place in the formation. The stranded ones, children of this node, drift
## where they are, out of the fleet, until the pilot flies close to them (see StrandedShips). Each one then takes
## the next free place behind the mothership, which waits (see FleetFormation).
## Once they are all back, the latecomers, children of the Latecomers node, jump in near the pilot
## and join on their own. The fleet then sets off right away, the last ones catching up on the way:
## the pilot has nothing left to do, so nobody waits for them to be in place.

## Every ship is back: the fleet can set off
signal fleet_regrouped

## Said by the commander when the latecomers jump in
@export_multiline var latecomers_message = "More ships, jumping in!"
## Said by the commander once every ship is back
@export_multiline var set_off_message = "Everyone's here! To the rift!"

@export_group("Pace")
## Pause once every ship is back, before setting off
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var set_off_delay = 0.5
## Pause between the last stranded ship found and the latecomers jumping in
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var latecomers_delay = 1.0
## Where the latecomers come out: that far from the pilot, so that they show up on screen,
## on the side where they are the farthest from the fleet, so that their wormholes don't cover it.
## Never below the pilot nor up on the left: the HUD, the radio and the minimap are there.
@export_range(100.0, 1000.0, 10.0) var latecomers_distance = 340.0
## Far enough from the fleet: past that, the first side in order wins (right, then up)
const LATECOMERS_ROOM = 500.0
## Their places from the scene are spread by that much, so that their wormholes don't pile up
@export_range(0.5, 5.0, 0.1) var latecomers_spread = 1.8
## They come out one after the other
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var latecomers_stagger = 0.5

var _regrouped = false
## Latecomers still to jump in and join, once the stranded ships are all back
var _latecomers: Array[Node] = []
var _latecomers_called = false

func _ready():
	super()
	var latecomers = get_node_or_null("Latecomers")
	if latecomers != null:
		_latecomers.assign(latecomers.get_children())
	# Out of play until they jump in
	for ship in _latecomers:
		ship.leave_fleet()
		ship.visible = false
		ship.take_out_of_play()

## Called by the world: the mothership waits, the ships with it go to their place in the formation,
## the stranded ships drift where they are
func begin(world: AbstractWorld, heading: Vector2):
	super(world, heading)
	world.fleet_formation.line_up(world.flock, heading)
	world.follow_mother_ship()

func is_regrouped() -> bool:
	return _regrouped

func _physics_process(delta):
	# Nothing happens until the sector has started and the player has control
	if _world == null or _regrouped or not _world.started:
		return
	_look_for_pilot(delta)
	_update_regroup()

func _update_regroup():
	if not stranded().is_empty():
		return
	if not _latecomers.is_empty():
		if not _latecomers_called:
			_bring_latecomers()
		return
	_set_off()

## The latecomers jump in on screen, near the pilot and away from the fleet, then join
func _bring_latecomers():
	_latecomers_called = true
	await get_tree().create_timer(latecomers_delay, false).timeout
	if not is_inside_tree() or _world.mother_ship == null:
		return
	_world.bark(latecomers_message)
	var arrival = _latecomers_arrival()
	var toward_fleet = (_world.mother_ship.global_position - arrival).normalized()
	# They keep their places from the scene, spread around where they come out
	var cluster_center = Vector2.ZERO
	for ship in _latecomers:
		cluster_center += ship.position / _latecomers.size()
	for i in _latecomers.size():
		var destination = arrival + (_latecomers[i].position - cluster_center) * latecomers_spread
		_jump_in(_latecomers[i], destination, toward_fleet, i * latecomers_stagger)

## On the right of the pilot or above it, a point clear of the fleet
func _latecomers_arrival() -> Vector2:
	var pilot = _world.player.global_position
	var fleet = get_tree().get_nodes_in_group(Groups.FLOCK)
	var best = pilot
	var best_distance = -1.0
	for i in 7:
		# From the right to the top-left
		var point = pilot + Vector2.from_angle(-i * PI / 8) * latecomers_distance
		var closest = LATECOMERS_ROOM
		for ship in fleet:
			closest = minf(closest, ship.global_position.distance_to(point))
		if closest > best_distance:
			best_distance = closest
			best = point
	return best

func _jump_in(ship: AbstractCivilianShip, destination: Vector2, heading: Vector2, delay: float):
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	if not is_inside_tree():
		return
	ship.rotation = heading.angle()
	ship.rotation_target = ship.rotation
	if not await WarpArrival.bring_in(ship, destination, self) or not is_inside_tree():
		return
	_latecomers.erase(ship)
	# The commander announced them: they say nothing on top of it. The fleet is about to set off:
	# nobody goes back to guard the rear, a ship sent there would be left alone behind.
	rescue(ship, false, true)

func _set_off():
	_regrouped = true
	await get_tree().create_timer(set_off_delay, false).timeout
	if not is_inside_tree():
		return
	_world.bark(set_off_message)
	fleet_regrouped.emit()
