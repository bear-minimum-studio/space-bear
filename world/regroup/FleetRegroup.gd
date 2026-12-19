extends Node2D
class_name FleetRegroup

## The fleet came out of the jump scattered. The ships already in the Flock are with the mothership:
## they start at their place in the formation. The stranded ones, children of this node, drift
## where they are, out of the fleet, until the pilot flies close to them. Each one then takes
## the next free place behind the mothership, which waits: rows of a few ships, big ones taking
## more room, slightly staggered so that it doesn't look like a parade.
## Once they are all back, the latecomers, children of the Latecomers node, jump in near the pilot
## and join on their own. Then, once the whole fleet is in place, it sets off.
## Some of them talk, in a bubble above them: calls for help, then thanks.

## The whole fleet is in place: it can set off
signal fleet_regrouped

const STRANDED_GROUP = "stranded"

## How close the pilot must fly to a stranded ship to bring it back
@export var rescue_radius = 320.0
## Said by the commander when the latecomers jump in
@export_multiline var latecomers_message = "Wait, more ships are jumping in! It's the rest of the fleet!"
## Said by the commander once the whole fleet is in place
@export_multiline var set_off_message = "Everyone's here. All ships, follow me to the rift!"

## Ships per row, when they are all small
const COLUMNS = 4
## Size of a place in a row, across and along the route. A ship takes as many as its size needs.
const CELL_SIZE = 74.0
## Part of a sprite that is the ship itself, not empty margin
const SPRITE_FILL = 0.8
## From the mothership's center to the front of the first row
const FORMATION_START = 150.0
## Each ship is moved off its place by up to that much, in cells: a bit across, more along the route
const JITTER = Vector2(0.12, 0.3)
## Ships rush to their place
const JOIN_SPEED_BOOST = 8.0
const IN_PLACE_DISTANCE = 20.0
## Pause once everyone is in place, before setting off
const SET_OFF_DELAY = 1.5
## A ship joining says something now and then. The first one always does, so that the player notices.
const THANKS_CHANCE = 0.2
## Now and then, a stranded ship not too far from the pilot calls for help,
## once the commander has been quiet for that long
const CALL_INTERVAL = 5.5
const CALL_RANGE = 1600.0
## Pause between the last stranded ship found and the latecomers jumping in
const LATECOMERS_DELAY = 2.0
## Where the latecomers come out: that far from the pilot, so that they show up on screen,
## on the side where they are the farthest from the fleet, so that their wormholes don't cover it.
## Never below the pilot nor up on the left: the HUD, the radio and the minimap are there.
const LATECOMERS_DISTANCE = 340.0
## Far enough from the fleet: past that, the first side in order wins (right, then up)
const LATECOMERS_ROOM = 500.0
## Their places from the scene are spread by that much, so that their wormholes don't pile up
const LATECOMERS_SPREAD = 1.8
## They come out one after the other
const LATECOMERS_STAGGER = 0.5
## At most that many ships talk at once
const MAX_BUBBLES = 1

const CALLS_FOR_HELP = [
	"Help! Over here!",
	"Mayday, mayday!",
	"Our engines are dead...",
	"Is anyone out there?",
	"Mothership, do you read?",
	"Don't leave us behind!",
	"We lost everyone in the jump!",
	"Running on fumes here...",
]
const THANKS = [
	"Thank the stars!",
	"Falling in line!",
	"Right behind you!",
	"We thought we were lost!",
	"Good to see you, pilot!",
	"Following the Mothership.",
	"Phew... that was close.",
	"Engines back online!",
]

var _world: AbstractWorld
## The route: the places are behind the mothership
var _heading = Vector2.RIGHT
var _grid = FleetGrid.new(COLUMNS)
## Ships flying to their place: {ship, place}
var _joining: Array[Dictionary] = []
var _stranded_at_start = 0
var _rescued = 0
var _thanked = false
## Time since the commander last spoke
var _call_timer = 0.0
var _regrouped = false
## Latecomers still to jump in and join, once the stranded ships are all back
var _latecomers: Array[Node] = []
var _latecomers_called = false

func _ready():
	_stranded_at_start = stranded().size()
	for ship in stranded():
		_leave_fleet(ship)
		ship.add_to_group(STRANDED_GROUP)
	var latecomers = get_node_or_null("Latecomers")
	if latecomers != null:
		_latecomers.assign(latecomers.get_children())
	# Out of play until they jump in
	for ship in _latecomers:
		_leave_fleet(ship)
		ship.visible = false
		ship.process_mode = Node.PROCESS_MODE_DISABLED

func _leave_fleet(ship: Node):
	ship.remove_from_group("flock")
	ship.remove_from_group("ally")

## Stranded ships still waiting for the pilot
func stranded() -> Array:
	return get_children().filter(func(child): return child is AbstractCivilianShip)

## How many ships are out there to bring back, from the start. The latecomers are a surprise.
func stranded_count() -> int:
	return _stranded_at_start

## Called by the world: the mothership waits, the ships with it go to their place in the formation,
## the stranded ships drift where they are
func begin(world: AbstractWorld, heading: Vector2):
	_world = world
	_heading = heading
	for ship in world.flock.get_children():
		if ship is AbstractCivilianShip and ship != world.mother_ship:
			ship.global_position = _take_place(ship)
			ship.rotation = heading.angle()
			ship.rotation_target = ship.rotation
			ship.behavior.target_position = ship.global_position
	for ship in stranded():
		ship.behavior.target_position = ship.global_position

func is_regrouped() -> bool:
	return _regrouped

func _physics_process(delta):
	# Nothing happens until the sector has started and the player has control
	if _world == null or _regrouped or not _world._started:
		return
	var pilot: Node2D = _world.player
	for ship in stranded():
		if ship.global_position.distance_to(pilot.global_position) < rescue_radius:
			rescue(ship)
	_update_joining()
	# Nobody calls while the commander speaks
	if _world.intro_pending or Events.radio_playing:
		_call_timer = 0.0
		return
	_call_timer += delta
	if _call_timer >= CALL_INTERVAL:
		_call_timer = 0.0
		_call_for_help(pilot)

## The ship joins the fleet and flies to the next free place behind the mothership.
## It may say one of the lines, if any.
func rescue(ship: AbstractCivilianShip, lines: Array = THANKS):
	ship.remove_from_group(STRANDED_GROUP)
	ship.add_to_group("ally")
	ship.add_to_group("flock")
	ship.reparent(_world.flock)

	var place = _take_place(ship)
	ship.behavior.target_position = place
	ship.boost_speed(JOIN_SPEED_BOOST)
	_joining.append({"ship": ship, "place": place})

	_rescued += 1
	Events.ship_rescued.emit(ship)
	if not lines.is_empty() and (not _thanked or randf() < THANKS_CHANCE) and _say(ship, lines.pick_random()):
		_thanked = true

## The next free place in the formation, for that ship
func _take_place(ship: AbstractCivilianShip) -> Vector2:
	return _world.mother_ship.global_position + _place_offset(_grid.take(cells_for(ship)))

## How many places the ship takes: across, then along the route
static func cells_for(ship: AbstractCivilianShip) -> Vector2i:
	var sprite: Sprite2D = ship.ship
	if sprite.texture == null:
		return Vector2i.ONE
	var size = sprite.texture.get_size() * sprite.scale.abs() * SPRITE_FILL
	# Ships face right: their length is along x
	return Vector2i(maxi(ceili(size.y / CELL_SIZE), 1), maxi(ceili(size.x / CELL_SIZE), 1))

## From the mothership to the middle of those cells, slightly off
func _place_offset(cells: Rect2i) -> Vector2:
	return formation_offset(cells, _heading)

## From the mothership to the middle of those cells of the formation, slightly off,
## the fleet heading that way. Also used to line up a ready-made fleet (see Game.start_fleet).
static func formation_offset(cells: Rect2i, heading: Vector2) -> Vector2:
	var center = Vector2(cells.position) + Vector2(cells.size) / 2.0
	var across = (center.x - COLUMNS / 2.0 + randf_range(-JITTER.x, JITTER.x)) * CELL_SIZE
	var behind = FORMATION_START + (center.y + randf_range(-JITTER.y, JITTER.y)) * CELL_SIZE
	return -heading * behind + heading.orthogonal() * across

func _update_joining():
	for entry in _joining.duplicate():
		var ship = entry.ship
		if not is_instance_valid(ship):
			_joining.erase(entry)
			continue
		if ship.global_position.distance_to(entry.place) < IN_PLACE_DISTANCE:
			_joining.erase(entry)
			ship.reset_speed()
			# Faces the route, like the mothership
			ship.rotation_target = _heading.angle()
	if not stranded().is_empty():
		return
	if not _latecomers.is_empty():
		if not _latecomers_called:
			_bring_latecomers()
		return
	if _joining.is_empty():
		_set_off()

## The latecomers jump in on screen, near the pilot and away from the fleet, then join
func _bring_latecomers():
	_latecomers_called = true
	await get_tree().create_timer(LATECOMERS_DELAY, false).timeout
	if not is_inside_tree() or _world.mother_ship == null:
		return
	if latecomers_message != "":
		Events.radio_message.emit(latecomers_message)
	var arrival = _latecomers_arrival()
	var toward_fleet = (_world.mother_ship.global_position - arrival).normalized()
	# They keep their places from the scene, spread around where they come out
	var cluster_center = Vector2.ZERO
	for ship in _latecomers:
		cluster_center += ship.position / _latecomers.size()
	for i in _latecomers.size():
		var destination = arrival + (_latecomers[i].position - cluster_center) * LATECOMERS_SPREAD
		_jump_in(_latecomers[i], destination, toward_fleet, i * LATECOMERS_STAGGER)

## On the right of the pilot or above it, a point clear of the fleet
func _latecomers_arrival() -> Vector2:
	var pilot = _world.player.global_position
	var fleet = get_tree().get_nodes_in_group("flock")
	var best = pilot
	var best_distance = -1.0
	for i in 7:
		# From the right to the top-left
		var point = pilot + Vector2.from_angle(-i * PI / 8) * LATECOMERS_DISTANCE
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
	ship.visible = true
	var ui = ship.get_node("UI")
	ui.visible = false
	await WarpArrival.play(ship, ship, destination, self)
	if not is_instance_valid(ship) or not is_inside_tree():
		return
	ui.visible = true
	ship.process_mode = Node.PROCESS_MODE_INHERIT
	_latecomers.erase(ship)
	# The commander announced them: they say nothing on top of it
	rescue(ship, [])

func _set_off():
	_regrouped = true
	await get_tree().create_timer(SET_OFF_DELAY, false).timeout
	if not is_inside_tree():
		return
	if set_off_message != "":
		Events.radio_message.emit(set_off_message)
	fleet_regrouped.emit()

## A stranded ship in range of the pilot, but not right next to it, calls for help
func _call_for_help(pilot: Node2D):
	var callers = stranded().filter(func(ship):
		return ship.global_position.distance_to(pilot.global_position) < CALL_RANGE)
	if not callers.is_empty():
		_say(callers.pick_random(), CALLS_FOR_HELP.pick_random())

## The ship says the line, unless the commander is speaking or too many ships already talk
func _say(ship: Node2D, line: String) -> bool:
	if Events.radio_playing:
		return false
	var talking = get_tree().get_nodes_in_group(SpeechBubble.GROUP).size()
	if talking < MAX_BUBBLES or ship.get_node_or_null("UI/SpeechBubble") != null:
		SpeechBubble.say(ship, line)
		return true
	return false
