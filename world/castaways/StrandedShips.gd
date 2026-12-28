extends Node2D
class_name StrandedShips

## Ships out of the fleet, children of this node, waiting for the pilot to bring them back.
## The enemies don't know about them: nothing aims at them nor hits them until the pilot flies close to them.
## Each one then joins the fleet and flies to it on its own.
## Some of them talk, in a bubble above them: calls for help, then thanks.
## See FleetRegroup for the scattered fleet of the first sector, and Castaways for the ones met on the way.

## How close the pilot must fly to a stranded ship to bring it back
@export var rescue_radius = 320.0
## Said by the ships while they wait
@export var calls_for_help: Array[String] = [
	"Help! Over here!",
	"Mayday, mayday!",
	"Our engines are dead...",
	"Is anyone out there?",
	"Mothership, do you read?",
	"Don't leave us behind!",
	"We lost everyone in the jump!",
	"Running on fumes here...",
]
## Said by the ships when they join
@export var thanks: Array[String] = [
	"Thank the stars!",
	"Falling in line!",
	"Right behind you!",
	"We thought we were lost!",
	"Good to see you, pilot!",
	"Following the Mothership.",
	"Phew... that was close.",
	"Engines back online!",
]

@export_group("Talk")
## A ship joining says something now and then. The first one always does, so that the player notices.
@export_range(0.0, 1.0, 0.05) var thanks_chance = 0.2
## Now and then, a stranded ship not too far from the pilot calls for help,
## once the commander has been quiet for that long
@export_range(0.5, 30.0, 0.5, "suffix:s") var call_interval = 5.5
@export_range(0.0, 5000.0, 50.0) var call_range = 1600.0
## At most that many ships talk at once
const MAX_BUBBLES = 1

var _world: AbstractWorld
var _stranded_at_start = 0
var _thanked = false
## Time since the commander last spoke
var _call_timer = 0.0

func _ready():
	_stranded_at_start = stranded().size()
	for ship in stranded():
		ship.strand()

## Ships still waiting for the pilot
func stranded() -> Array:
	return get_children().filter(func(child): return child is AbstractCivilianShip)

## The places the ships still waiting take: {center, radius}. The meteors are sent past them.
func footprints() -> Array:
	return stranded().map(func(ship): return {"center": ship.global_position, "radius": 0.0})

## How many ships are out there to bring back, from the start
func stranded_count() -> int:
	return _stranded_at_start

## Called by the world once it is ready: the ships drift where they are
func begin(world: AbstractWorld, _heading: Vector2):
	_world = world
	for ship in stranded():
		ship.behavior.head_for(ship.global_position)

## The ships close to the pilot join the fleet, the others call for help
func _look_for_pilot(delta: float):
	var pilot: Node2D = _world.player
	for ship in stranded():
		if ship.global_position.distance_to(pilot.global_position) < rescue_radius:
			rescue(ship)
	# Nobody calls while the commander speaks
	if _world.intro_pending or _world.is_barking():
		_call_timer = 0.0
		return
	_call_timer += delta
	if _call_timer >= call_interval:
		_call_timer = 0.0
		_call_for_help(pilot)

## The ship joins the fleet and flies to it. It may say thanks, unless it is `quiet`.
## The others may have to move to guard the rear, unless `guarded` is false.
func rescue(ship: AbstractCivilianShip, guarded := true, quiet := false):
	ship.join_fleet()
	_world.take_in(ship, guarded)
	Events.ship_rescued.emit(ship)
	if not quiet and not thanks.is_empty() and (not _thanked or randf() < thanks_chance) and _say(ship, thanks.pick_random()):
		_thanked = true

## A stranded ship in range of the pilot, but not right next to it, calls for help
func _call_for_help(pilot: Node2D):
	var callers = stranded().filter(func(ship):
		return ship.global_position.distance_to(pilot.global_position) < call_range)
	if not callers.is_empty() and not calls_for_help.is_empty():
		_say(callers.pick_random(), calls_for_help.pick_random())

## The ship says the line, unless the commander is speaking or too many ships already talk
func _say(ship: Node2D, line: String) -> bool:
	if _world.is_barking():
		return false
	var talking = get_tree().get_nodes_in_group(SpeechBubble.GROUP).size()
	if talking < MAX_BUBBLES or SpeechBubble.of(ship) != null:
		SpeechBubble.say(ship, line)
		return true
	return false
