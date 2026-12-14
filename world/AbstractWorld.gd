extends Node2D

class_name AbstractWorld

# Do not rename, used publicly
@onready var player = $Player
# Do not rename, used publicly
@onready var camera = $Player/Camera2D
# Do not rename, used publicly
@onready var mother_ship = $Flock/MotherShip

@onready var flock = $Flock
@onready var wormhole = $Wormhole
@onready var squadrons_handler = $SquadronsHandler
@onready var initial_distance_to_wormhole = (wormhole.global_position - mother_ship.global_position).length()

## Objectives tracked during the sector. When empty, the mission text is shown instead, one objective per line
@export var objectives: Array[Objective] = []
@export_multiline var mission = ""
## Keep the mission on screen for the whole sector instead of fading it out
@export var keep_mission_visible = false

@export_group("Story")
## Said by the commander when the sector starts
@export_multiline var intro_message = ""
## The wormhole stays a small unstable rift until every tracked objective is done
@export var rift_opens_on_objectives = false
@export_multiline var rift_open_message = "The rift is stable! All ships, into the wormhole!"
## Messages and enemy waves, triggered by the fleet's progress
@export var events: Array[SectorEvent] = []

var _started = false
var _next_event = 0

func _ready():
	WorldReference.current_world = self
	var initial_flock = get_node_or_null("Flock/InitialFlock")
	if initial_flock != null:
		initial_flock.initialize()
	get_tree().call_group("flock", "set_convoy_path", wormhole.global_position, mother_ship.global_position)
	events.sort_custom(func(a, b): return a.at_progress < b.at_progress)
	if rift_opens_on_objectives:
		wormhole.close()
		Events.sector_objectives_completed.connect(_on_objectives_completed)

## Called by Game once the sector is on screen and the player has control
func start_sector():
	_started = true
	if intro_message != "":
		Events.radio_message.emit(intro_message)

func _on_objectives_completed():
	if rift_open_message != "":
		Events.radio_message.emit(rift_open_message)
	wormhole.open()

func _get_wormhole_percentage():
	if mother_ship == null:
		# Happens if the mothership dies
		# The game should restart immediately, we show a 0 progress for only one frame
		return 0

	var distance_to_wormhole_center = (wormhole.global_position - mother_ship.global_position).length()
	var distance_to_wormhole_exterior = distance_to_wormhole_center - wormhole.get_collision_size()
	var initial_distance_to_wormhole_exterior = initial_distance_to_wormhole - wormhole.get_collision_size()
	return  1 - (distance_to_wormhole_exterior / initial_distance_to_wormhole_exterior)

func _physics_process(_delta):
	var progress = _get_wormhole_percentage()
	Events.mothership_advance.emit(progress)
	if _started:
		_trigger_events(progress)

func _trigger_events(progress: float):
	while _next_event < events.size() and progress >= events[_next_event].at_progress:
		_trigger_event(events[_next_event])
		_next_event += 1

func _trigger_event(event: SectorEvent):
	if event.message != "":
		Events.radio_message.emit(event.message)
	if event.enemies.is_empty() or mother_ship == null:
		return

	var heading = (wormhole.global_position - mother_ship.global_position).normalized()
	var direction = {
		SectorEvent.Direction.AHEAD: heading,
		SectorEvent.Direction.BEHIND: -heading,
		SectorEvent.Direction.LEFT: heading.orthogonal(),
		SectorEvent.Direction.RIGHT: -heading.orthogonal(),
	}[event.direction]
	var center = mother_ship.global_position + direction * event.distance
	var side = direction.orthogonal()
	for i in event.enemies.size():
		var enemy = event.enemies[i].instantiate()
		var offset = (i - (event.enemies.size() - 1) / 2.0) * event.spacing
		$Enemies.add_child(enemy)
		enemy.global_position = center + side * offset
		enemy.rotation = (-direction).angle()

func get_global_position_to_fleet_proportion(node: Node2D) -> float:
	return mother_ship.get_global_position_to_fleet_proportion(node)
