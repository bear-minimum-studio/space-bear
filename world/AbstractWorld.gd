extends Node2D

class_name AbstractWorld

## Base of the sectors: scenes inherited from AbstractWorld.tscn.
## The nodes every sector has are the ones of the "Nodes" group below, set in AbstractWorld.tscn: everyone uses
## them through these properties, never by their path. They can be used before the sector enters the tree.
## A sector may also have, as children of its root:
## - one FleetRegroup, for a fleet that starts scattered;
## - any number of Castaways, for the ships met on the way.

## The fleet came out of the jump scattered: it waits until the pilot brings every ship back.
## null in the sectors where the fleet starts complete.
@onready var regroup: FleetRegroup = Helpers.find_in_array(get_children(), func(node): return node is FleetRegroup)
@onready var initial_distance_to_wormhole = (wormhole.global_position - mother_ship.global_position).length()

## Objectives tracked during the sector. When empty, the mission text is shown instead, one objective per line
@export var objectives: Array[Objective] = []
@export_multiline var mission = ""
## Keep the mission on screen for the whole sector instead of fading it out
@export var keep_mission_visible = false
## The objectives show up one step at a time, each step once the previous one is done,
## instead of all at once. They all count from the start of the sector anyway.
@export var objectives_in_steps = false

## How the fleet lines up behind the mothership when it arrives in the sector
@export var fleet_formation: FleetFormation = preload("res://world/formation/FleetFormation.tres")

## How strong the enemies of the waves are, compared to normal (see AbstractEnemy.strengthen)
@export_range(1.0, 5.0, 0.05) var enemy_strength = 1.0

## Already set in AbstractWorld.tscn: nothing to do in the sectors
@export_group("Nodes")
@export var player: Player
## Travels with the pilot, as its child
@export var camera: GameCamera
## The ships of the fleet, the mothership included, are its children
@export var flock: Node2D
@export var mother_ship: MotherShip
@export var wormhole: Wormhole
## The asteroids and the enemies of the sector are their children, the ones put in the scene
## as well as the ones that come later
@export var asteroids: Node2D
@export var enemies: Node2D
@export var background: SectorBackground
## Sends the enemies, asteroids and messages of the sector's events
@export var event_spawner: SectorEventSpawner
## The fleet going through the wormhole, once it is close
@export var evacuation: Evacuation
## Tells when enemies are coming: the fleet closes ranks
@export var fleet_alert: FleetAlert

@export_group("Story")
## Shown instead of "Sector N"
@export var title = ""
## The dialogue at the start of the sector (see Dialogue)
@export_multiline var intro_message = ""
## A quiet moment once the player has control, before the commander speaks
## and the objectives show up
@export var intro_delay = 0.0
## No wormhole to wait for: the fleet cruises along its route, and once every tracked objective
## is done, a rift opens right ahead of it. The wormhole's place in the scene only gives the route's direction.
@export var rift_appears_on_objectives = false
## How far ahead of the mothership the rift opens
@export var rift_distance = 1100.0
@export_multiline var rift_open_message = "A rift, right ahead! All ships, go!"
## Messages, enemy waves and drifting asteroids, triggered by the fleet's progress
## or by the objective steps showing up
@export var events: Array[SectorEvent] = []

## Until the rift opens, the fleet heads for a point that far along its route, that it never reaches
const CRUISE_DISTANCE = 100000.0

const MAX_WAITING_BARKS = 2

## The intro is done: the commander has spoken, the objectives can show up
signal intro_done

## The sector is on screen and the player has control
var started = false
## Between the start of the sector and the end of the commander's intro
var intro_pending = false
var _next_event = 0
## Waves waiting for their delay, after an objective step: {event, timer}
var _delayed_waves: Array[Dictionary] = []
## Events triggered by the fleet's progress, in order
var _progress_events: Array[SectorEvent] = []
## Enemies killed give ore. Not while the pilot is called into the wormhole: it would be
## too easy to stay behind and farm the horde
var kills_pay = true
var _rift_appeared = false
## Waiting for the previous one to be over: MAX_WAITING_BARKS at most, an old alert is of no use
var _barks: Array[String] = []
var _bark_bubble = null
## Direction of the sector's route, from the mothership's start to the wormhole.
## Waves come from directions relative to it, so they make sense even when
## the mothership sits right next to the wormhole.
var route_heading = Vector2.RIGHT

func _ready():
	WorldReference.current_world = self
	route_heading = _heading_to_wormhole()
	if regroup != null:
		# The fleet waits where it is until it is complete
		mother_ship.behavior.head_for(mother_ship.global_position)
		regroup.begin(self, route_heading)
		regroup.fleet_regrouped.connect(_set_off)
		for objective in objectives:
			if objective.type == Objective.Type.RESCUE_SHIPS:
				objective.target_count = regroup.stranded_count()
	elif rift_appears_on_objectives:
		wormhole.close()
		wormhole.visible = false
		_set_course(mother_ship.global_position + route_heading * CRUISE_DISTANCE)
		Events.sector_objectives_completed.connect(_on_objectives_completed)
	else:
		_set_course(wormhole.global_position)
	for castaways in _castaways():
		castaways.begin(self, route_heading)
	_progress_events.assign(events.filter(func(event): return event.after_step < 0))
	_progress_events.sort_custom(func(a, b): return a.at_progress < b.at_progress)
	Events.objective_step_shown.connect(_on_objective_step_shown)
	Events.ship_upgraded.connect(_on_ship_upgraded)

## The mothership heads for that point, the others follow it.
func _set_course(destination: Vector2):
	mother_ship.behavior.head_for(destination)
	follow_mother_ship()

## Every ship flies to its place in the formation, and keeps it.
## Not with call_group: it skips the ships that just came from the previous sector (Godot leaves out
## the nodes removed from the tree during the same frame), they would keep heading for the old wormhole.
func follow_mother_ship():
	for ship in civilians():
		send_to_place(ship)

## The ship flies to its place in the formation, loose or tight, and keeps it
func send_to_place(ship: AbstractCivilianShip):
	# Put in the scene by hand, without a place: it stays where it is from the mothership
	var place = fleet_formation.place_of(ship, route_heading, not fleet_alert.on_alert) if fleet_formation.has_place(ship) \
		else ship.global_position - mother_ship.global_position
	ship.behavior.follow(mother_ship, place, route_heading)

## A ship found on the way joins the fleet: it flies to the next free place behind the mothership,
## or straight to the wormhole if the fleet is already going through.
## The others may have to move to guard the rear, unless `guarded` is false.
func take_in(ship: AbstractCivilianShip, guarded := true):
	ship.reparent(flock)
	if evacuation.is_active:
		evacuation.send_through(ship)
		return
	fleet_formation.add_ship(ship, flock, guarded)
	ship.behavior.join()
	follow_mother_ship()

## Enemies are coming: the ships close ranks. No more of them: the ships spread out.
## Not once the fleet is going through the wormhole: nobody is in formation anymore.
func _on_fleet_alert_changed(_on_alert: bool):
	if mother_ship != null and not evacuation.is_active:
		follow_mother_ship()
		if fleet_alert.on_alert:
			_announce_alert()
		else:
			_announce_all_clear()

## The mothership calls the ships to battle formation, once the player is there to see it
func _announce_alert():
	if started and fleet_alert.on_alert and mother_ship != null and not is_barking() and fleet_alert.announcement != "":
		SpeechBubble.say(mother_ship, fleet_alert.announcement, true)

## The mothership tells the ships that they can spread out again
func _announce_all_clear():
	if started and mother_ship != null and not is_barking() and fleet_alert.all_clear_announcement != "":
		SpeechBubble.say(mother_ship, fleet_alert.all_clear_announcement, true)

## An upgraded ship may take another place, and others make room for it.
## Not once the fleet is going through the wormhole: nobody is in formation anymore.
func _on_ship_upgraded(ship: AbstractCivilianShip):
	if ship == null or mother_ship == null or evacuation.is_active \
			or not ship.is_in_group(Groups.FLOCK) or not fleet_formation.has_place(ship):
		return
	fleet_formation.adapt_to_upgrade(ship, flock)
	follow_mother_ship()

## Something short said in the middle of the action, in a bubble that stays on screen: the game goes on.
## Said by the mothership, or by someone else as in a dialogue. One at a time, the next ones wait for their turn.
## Nothing happens without a text.
func bark(text: String):
	if text == "":
		return
	_barks.append(text)
	if _barks.size() > MAX_WAITING_BARKS:
		_barks.pop_front()
	_say_next_bark()

func is_barking() -> bool:
	return is_instance_valid(_bark_bubble) or not _barks.is_empty()

func _say_next_bark():
	if _barks.is_empty() or is_instance_valid(_bark_bubble):
		return
	var parsed = Dialogue.parse_line(_barks.pop_front())
	var ship = speaker(parsed[0])
	if ship != null:
		_bark_bubble = SpeechBubble.say(ship, parsed[1], true)

## Who has that name in the dialogues. null if nobody does right now.
func speaker(speaker_name: String) -> Node2D:
	if mother_ship == null:
		return null
	match speaker_name:
		"Pilot":
			return player
		"Civilian":
			return Helpers.find_nearest_node(player, civilians())
		"Survivor":
			return Helpers.find_nearest_node(mother_ship, get_tree().get_nodes_in_group(Groups.STRANDED))
	return mother_ship

## Called by Game once the sector is on screen and the player has control
func start_sector():
	started = true
	intro_pending = true
	_play_intro()

## The quiet moment, then the intro, with the ships to save in the sector if any, until it has been read
func _play_intro():
	if intro_delay > 0.0:
		await get_tree().create_timer(intro_delay, false).timeout
	var dialogues = [intro_message] + _castaways().map(func(castaways): return castaways.intro())
	dialogues = dialogues.filter(func(text): return text != "")
	if not dialogues.is_empty():
		Events.dialogue.emit("\n\n".join(dialogues))
	if Events.dialogue_open:
		await Events.dialogue_done
	intro_pending = false
	# Enemies were already coming during the arrival
	_announce_alert()
	intro_done.emit()

## The whole fleet is in line: it heads for the wormhole, each ship keeping its place
func _set_off():
	if mother_ship == null:
		return
	_set_course(wormhole.global_position)

## The rift opens right ahead of the fleet, which heads for it
func _on_objectives_completed():
	if _rift_appeared or mother_ship == null:
		return
	_rift_appeared = true
	bark(rift_open_message)
	wormhole.global_position = mother_ship.global_position + route_heading * rift_distance
	initial_distance_to_wormhole = rift_distance
	_set_course(wormhole.global_position)
	wormhole.scale = Vector2.ONE * 0.01
	wormhole.visible = true
	wormhole.open()

## Events waiting for an objective step go off a while after it shows up, unless the sector is over by then
func _on_objective_step_shown(step: int):
	for event in events:
		if event.after_step != step:
			continue
		if event.delay > 0.0:
			var timer = get_tree().create_timer(event.delay, false)
			if not event.enemies.is_empty():
				_delayed_waves.append({"event": event, "timer": timer})
			timer.timeout.connect(func():
				if is_inside_tree() and not evacuation.is_active:
					event_spawner.trigger(event))
		elif not evacuation.is_active:
			event_spawner.trigger(event)

## Before the enemies of the next wave reach the fleet, for the waves already on their schedule,
## the evacuation's included. INF if there is none.
func seconds_to_next_wave() -> float:
	var seconds = evacuation.seconds_to_attack()
	_delayed_waves = _delayed_waves.filter(func(wave): return wave.timer.time_left > 0.0)
	for wave in _delayed_waves:
		seconds = minf(seconds, wave.timer.time_left + event_spawner.flight_time(wave.event))
	if not started or rift_appears_on_objectives or mother_ship == null:
		return seconds
	for event in _progress_events.slice(_next_event):
		if not event.enemies.is_empty():
			var distance = maxf(event.at_progress - _get_wormhole_percentage(), 0.0) * (initial_distance_to_wormhole - wormhole.get_collision_size())
			seconds = minf(seconds, distance / mother_ship.speed + event_spawner.flight_time(event))
	return seconds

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
	_say_next_bark()
	# No progress to show when the rift opens on objectives: the HUD hides it
	if not rift_appears_on_objectives:
		Events.mothership_advance.emit(_get_wormhole_percentage())
		if started:
			_trigger_events(_get_wormhole_percentage())

func _trigger_events(progress: float):
	while _next_event < _progress_events.size() and progress >= _progress_events[_next_event].at_progress:
		event_spawner.trigger(_progress_events[_next_event])
		_next_event += 1

## The ships of the fleet, without the mothership
func civilians() -> Array:
	return get_tree().get_nodes_in_group(Groups.FLOCK).filter(
		func(ship): return ship is AbstractCivilianShip and not ship is MotherShip)

## The whole fleet: the mothership, unless it was destroyed, and the civilians
func fleet() -> Array:
	return ([mother_ship] if mother_ship != null else []) + civilians()

## The groups of ships out of the fleet, that wait for the pilot: the Regroup and the Castaways
func stranded_groups() -> Array:
	return get_children().filter(func(node): return node is StrandedShips)

func _castaways() -> Array:
	return stranded_groups().filter(func(group): return group is Castaways)

## The wormhole is somewhere on the route: not while the rift that the objectives open is still to come
func has_wormhole_ahead() -> bool:
	return not rift_appears_on_objectives or _rift_appeared

## Brings back the ships that went through, before they go to the next sector (see welcome)
func restore_jumped_ships():
	# With the ones brought back at the last moment, that the pilot didn't wait for
	for ship in get_tree().get_nodes_in_group(Groups.JUMPED) + civilians():
		ship.unpark()
	mother_ship.unpark()

## The fleet and the pilot come from the previous sector, which is left without them. They replace the ones
## of the scene, only a mothership and a pilot, and start from the same spots: the fleet in formation,
## heading for this sector's wormhole. Called before this sector enters the tree.
func welcome(previous: AbstractWorld):
	previous.restore_jumped_ships()
	previous.mother_ship.position = mother_ship.position
	_replace(flock, previous.flock)
	_replace(player, previous.player)
	flock = previous.flock
	mother_ship = previous.mother_ship
	player = previous.player
	camera = previous.camera
	line_up_fleet()

## The newcomer leaves its sector and takes the place of that node of the scene
func _replace(node: Node2D, newcomer: Node2D):
	newcomer.position = node.position
	newcomer.get_parent().remove_child(newcomer)
	remove_child(node)
	node.queue_free()
	add_child(newcomer)

## Puts the fleet in formation behind the mothership. Works before the sector enters the tree.
func line_up_fleet():
	fleet_formation.line_up(flock, _heading_to_wormhole())

func _heading_to_wormhole() -> Vector2:
	return (wormhole.position - flock.position - mother_ship.position).normalized()
