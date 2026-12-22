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
## The fleet came out of the jump scattered: it waits until the pilot brings every ship back
@onready var regroup: FleetRegroup = get_node_or_null("Regroup")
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

@export_group("Story")
## Said by the commander when the sector starts
@export_multiline var intro_message = ""
## A quiet moment once the player has control, before the commander speaks
## and the objectives show up
@export var intro_delay = 0.0
## No wormhole to wait for: the fleet cruises along its route, and once every tracked objective
## is done, a rift opens right ahead of it. The wormhole's place in the scene only gives the route's direction.
@export var rift_appears_on_objectives = false
## How far ahead of the mothership the rift opens
@export var rift_distance = 1100.0
@export_multiline var rift_open_message = "A rift is opening right ahead! All ships, head for it!"
## Messages, enemy waves and drifting asteroids, triggered by the fleet's progress
## or by the objective steps showing up
@export var events: Array[SectorEvent] = []

@export_group("Evacuation")
## Once the mothership is this close to the open wormhole, it moves aside to guard it
## and the civilians go through, one after the other
@export var evacuation_distance = 650.0
@export_multiline var evacuation_message = "All civilians, through the rift! Pilot, cover them until the last one is through."
## Enemies attacking while the civilians go through. Its progress is not used.
@export var evacuation_wave: SectorEvent
## More waves while the civilians go through: a horde of small enemies coming from everywhere.
## Each wave comes once that share of the civilians is through, its progress from 0 to 1.
## The last ones are the safest to make big: few civilians are left to protect by then.
@export var evacuation_horde: Array[SectorEvent] = []
@export_multiline var mothership_jump_message = "Everyone is through. Mothership jumping, follow us through, pilot!"

## Where the mothership waits during the evacuation, from the wormhole:
## back along the way it came, and to its side
const GUARD_BACK_DISTANCE = 80.0
const GUARD_SIDE_DISTANCE = 280.0
## Ships keep their momentum when entering the wormhole, then curve toward its center
## and speed up, shrinking as they get closer
const SWALLOW_ACCELERATION = 350.0
const SWALLOW_MAX_SPEED = 900.0
const SWALLOW_TURN_RATE = 6.0
const SWALLOW_MIN_SCALE = 0.05
## How long the pilot takes to be sucked into the wormhole
const PILOT_SWALLOW_DURATION = 0.9
const SWALLOW_MAX_DURATION = 2.5
## Enemy waves never show up closer to the wormhole than this, along the route
const MIN_SPAWN_DISTANCE_BEFORE_WORMHOLE = 400.0
## The fleet rushes during the evacuation, so that it doesn't drag on
const EVACUATION_SPEED_BOOST = 2.5
const ASTEROID_SCENE = preload("res://world/asteroids/Asteroid.tscn")
## Until the rift opens, the fleet heads for a point that far along its route, that it never reaches
const CRUISE_DISTANCE = 100000.0
## Enemies jumping in come out one after the other
const WARP_IN_STAGGER = 0.5
## Their wormholes open on screen, at least this far from its edges, in screen proportion
const WARP_IN_SCREEN_MARGIN = 0.12

## The intro is done: the commander has spoken, the objectives can show up
signal intro_done

var _started = false
## Between the start of the sector and the end of the commander's intro
var intro_pending = false
var _next_event = 0
## Events triggered by the fleet's progress, in order
var _progress_events: Array[SectorEvent] = []
var _evacuating = false
## Civilians when the evacuation started
var _evacuating_civilians = 0
## Waves of the evacuation horde still to come, in order
var _horde: Array[SectorEvent] = []
var _mothership_jumping = false
## The fleet is through, the sector ends once the pilot is
var _waiting_for_pilot = false
var _pilot_jumping = false
## Enemies killed give ore. Not while the pilot is called into the wormhole: it would be
## too easy to stay behind and farm the horde
var kills_pay = true
var _rift_appeared = false
## Direction of the sector's route, from the mothership's start to the wormhole.
## Waves come from directions relative to it, so they make sense even when
## the mothership sits right next to the wormhole.
var _route_heading = Vector2.RIGHT
## Ships being sucked into the wormhole: {ship, velocity, start_distance, on_swallowed}
var _swallowing: Array[Dictionary] = []

func _ready():
	WorldReference.current_world = self
	_route_heading = _heading_to_wormhole()
	if regroup != null:
		# The fleet waits where it is until it is complete
		for ship in get_tree().get_nodes_in_group("flock"):
			ship.behavior.target_position = ship.global_position
		regroup.begin(self, _route_heading)
		regroup.fleet_regrouped.connect(_set_off)
		for objective in objectives:
			if objective.type == Objective.Type.RESCUE_SHIPS:
				objective.target_count = regroup.stranded_count()
	elif rift_appears_on_objectives:
		wormhole.close()
		wormhole.visible = false
		_set_course(mother_ship.global_position + _route_heading * CRUISE_DISTANCE)
		Events.sector_objectives_completed.connect(_on_objectives_completed)
	else:
		_set_course(wormhole.global_position)
	_progress_events.assign(events.filter(func(event): return event.after_step < 0))
	_progress_events.sort_custom(func(a, b): return a.at_progress < b.at_progress)
	Events.objective_step_shown.connect(_on_objective_step_shown)
	wormhole.ship_entered.connect(_on_ship_entered_wormhole)
	Events.player_reached_wormhole.connect(_on_player_reached_wormhole)

## The whole fleet heads for that point, each ship keeping its place in the formation.
## Not with call_group: it skips the ships that just came from the previous sector (Godot leaves out
## the nodes removed from the tree during the same frame), they would keep heading for the old wormhole.
func _set_course(destination: Vector2):
	for ship in get_tree().get_nodes_in_group("flock"):
		ship.set_convoy_path(destination, mother_ship.global_position)

## Called by Game once the sector is on screen and the player has control
func start_sector():
	_started = true
	intro_pending = true
	_play_intro()

## The quiet moment, then the commander's intro, until it has been said
func _play_intro():
	if intro_delay > 0.0:
		await get_tree().create_timer(intro_delay, false).timeout
	if intro_message != "":
		Events.radio_message.emit(intro_message)
		if Events.radio_playing:
			await Events.radio_messages_done
	intro_pending = false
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
	if rift_open_message != "":
		Events.radio_message.emit(rift_open_message)
	wormhole.global_position = mother_ship.global_position + _route_heading * rift_distance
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
			get_tree().create_timer(event.delay, false).timeout.connect(func():
				if is_inside_tree() and not _evacuating:
					_trigger_event(event))
		elif not _evacuating:
			_trigger_event(event)

func _get_wormhole_percentage():
	if mother_ship == null:
		# Happens if the mothership dies
		# The game should restart immediately, we show a 0 progress for only one frame
		return 0

	var distance_to_wormhole_center = (wormhole.global_position - mother_ship.global_position).length()
	var distance_to_wormhole_exterior = distance_to_wormhole_center - wormhole.get_collision_size()
	var initial_distance_to_wormhole_exterior = initial_distance_to_wormhole - wormhole.get_collision_size()
	return  1 - (distance_to_wormhole_exterior / initial_distance_to_wormhole_exterior)

func _physics_process(delta):
	_update_swallowing(delta)
	# No progress to show when the rift opens on objectives: the HUD hides it
	if not rift_appears_on_objectives:
		Events.mothership_advance.emit(_get_wormhole_percentage())
	if _started:
		if not rift_appears_on_objectives:
			_trigger_events(_get_wormhole_percentage())
		if not _evacuating and wormhole.is_open and mother_ship != null \
				and mother_ship.global_position.distance_to(wormhole.global_position) < evacuation_distance:
			_start_evacuation()

func _trigger_events(progress: float):
	while _next_event < _progress_events.size() and progress >= _progress_events[_next_event].at_progress:
		_trigger_event(_progress_events[_next_event])
		_next_event += 1

func _trigger_event(event: SectorEvent):
	if event.message != "":
		Events.radio_message.emit(event.message)
	_spawn_wave(event)
	_spawn_drifting_asteroids(event)

func _event_direction(event: SectorEvent) -> Vector2:
	var heading = _route_heading
	return {
		SectorEvent.Direction.AHEAD: heading,
		SectorEvent.Direction.BEHIND: -heading,
		SectorEvent.Direction.LEFT: heading.orthogonal(),
		SectorEvent.Direction.RIGHT: -heading.orthogonal(),
	}[event.direction]

## Nothing comes out from beyond the wormhole
func _before_wormhole(point: Vector2) -> Vector2:
	# No wormhole ahead yet
	if rift_appears_on_objectives and not _rift_appeared:
		return point
	var beyond_wormhole = (point - wormhole.global_position).dot(_route_heading) + MIN_SPAWN_DISTANCE_BEFORE_WORMHOLE
	if beyond_wormhole > 0.0:
		point -= _route_heading * beyond_wormhole
	return point

func _spawn_wave(event: SectorEvent):
	if event.enemies.is_empty() or mother_ship == null:
		return

	var direction = _event_direction(event)
	var center = _before_wormhole(mother_ship.global_position + direction * event.distance)
	var side = direction.orthogonal()
	for i in event.enemies.size():
		var enemy = event.enemies[i].instantiate()
		var offset = (i - (event.enemies.size() - 1) / 2.0) * event.spacing
		var spawn_position = center + side * offset + Vector2.from_angle(randf() * TAU) * randf() * event.scatter
		if event.warp_in:
			_warp_in_enemy(enemy, _warp_in_point(direction, i, event.enemies.size()), i * WARP_IN_STAGGER)
			continue
		$Enemies.add_child(enemy)
		enemy.global_position = spawn_position
		enemy.rotation = (-direction).angle()

## Enemies jumping in come out spread around the screen, so that their wormholes don't pile up:
## the first ones on the event's side, the others all around
func _warp_in_point(direction: Vector2, index: int, count: int) -> Vector2:
	var half_size = get_viewport().get_visible_rect().size / camera.zoom / 2.0 * (1.0 - WARP_IN_SCREEN_MARGIN * 2.0)
	var angle = direction.angle() + (index - (count - 1) / 2.0) * TAU / maxi(count, 1)
	return camera.get_screen_center_position() + Vector2(cos(angle) * half_size.x, sin(angle) * half_size.y)

## The enemy comes out of a small wormhole, headed for the fleet. It can't act
## nor be hurt until it is out.
func _warp_in_enemy(enemy: Node2D, destination: Vector2, delay: float):
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	if mother_ship == null:
		enemy.queue_free()
		return
	# The wormhole opens on screen, so that the player sees the enemy come out
	var origin = _clamp_on_screen(destination, WARP_IN_SCREEN_MARGIN)
	var heading = (mother_ship.global_position - origin).normalized()
	destination = origin + heading * WarpArrival.DISTANCE
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	$Enemies.add_child(enemy)
	enemy.global_position = destination
	enemy.rotation = heading.angle()
	var ui = enemy.get_node("UI")
	ui.visible = false
	enemy.health_system.invulnerable = true

	await WarpArrival.play(enemy, enemy, destination, self)
	if not is_instance_valid(enemy):
		return
	enemy.process_mode = Node.PROCESS_MODE_INHERIT
	enemy.health_system.invulnerable = false
	ui.visible = true

## A cloud of asteroids drifting toward the route, timed to cross it right where the fleet will be
func _spawn_drifting_asteroids(event: SectorEvent):
	if event.drifting_asteroids <= 0 or mother_ship == null:
		return

	var direction = _event_direction(event)
	var travel_time = event.asteroid_distance / event.asteroid_speed
	var meeting_point = _before_wormhole(mother_ship.global_position + _route_heading * mother_ship.speed * travel_time) \
		- _route_heading * _convoy_length() * event.asteroid_aim_along_fleet
	var center = meeting_point + direction * event.asteroid_distance
	for i in event.drifting_asteroids:
		var asteroid = ASTEROID_SCENE.instantiate()
		asteroid.resize(event.asteroid_scale)
		var along_route = (i - (event.drifting_asteroids - 1) / 2.0) / maxf(event.drifting_asteroids - 1, 1) * event.asteroid_spread
		# Staggered, so that they don't arrive as a wall
		var behind = randf_range(0.0, event.asteroid_distance * 0.35)
		$Asteroids.add_child(asteroid)
		asteroid.global_position = center + _route_heading * along_route + direction * behind
		asteroid.drift(-direction * event.asteroid_speed * randf_range(0.85, 1.15))

## How far the last civilian trails behind the mothership, along the route
func _convoy_length() -> float:
	var length = 0.0
	for ship in _civilians():
		length = maxf(length, (mother_ship.global_position - ship.global_position).dot(_route_heading))
	return length

func _clamp_on_screen(point: Vector2, margin: float) -> Vector2:
	var half_size = get_viewport().get_visible_rect().size / camera.zoom / 2.0 * (1.0 - margin * 2.0)
	var center = camera.get_screen_center_position()
	return point.clamp(center - half_size, center + half_size)

# --- Evacuation through the wormhole ---

func _civilians() -> Array:
	return get_tree().get_nodes_in_group("flock").filter(
		func(ship): return ship is AbstractCivilianShip and not ship is MotherShip)

## The mothership moves aside to guard the wormhole, the civilians head straight into it
func _start_evacuation():
	_evacuating = true
	if evacuation_message != "":
		Events.radio_message.emit(evacuation_message)
	if evacuation_wave != null:
		if evacuation_wave.message != "":
			Events.radio_message.emit(evacuation_wave.message)
		_spawn_wave(evacuation_wave)
	_evacuating_civilians = _civilians().size()
	_horde.assign(evacuation_horde)
	_horde.sort_custom(func(a, b): return a.at_progress < b.at_progress)
	_trigger_horde()

	var heading = (wormhole.global_position - mother_ship.global_position).normalized()
	mother_ship.behavior.target_position = wormhole.global_position \
		- heading * GUARD_BACK_DISTANCE + heading.orthogonal() * GUARD_SIDE_DISTANCE
	for ship in _civilians():
		ship.behavior.target_position = wormhole.global_position
		ship.boost_speed(EVACUATION_SPEED_BOOST)
	_check_evacuation_done()

func _on_ship_entered_wormhole(ship: Node2D):
	# Already being swallowed
	if ship.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	if ship is MotherShip:
		if _mothership_jumping:
			_swallow(ship, _on_mothership_through)
	elif ship is AbstractCivilianShip and ship.is_in_group("flock"):
		_swallow(ship, func():
			ship.park_after_jump()
			_trigger_horde()
			_check_evacuation_done())

## The last of the fleet is through: the pilot goes last
func _on_mothership_through():
	# Gone through: not left tiny in the middle of the wormhole. It comes back with unpark().
	mother_ship.visible = false
	_waiting_for_pilot = true
	kills_pay = false
	Events.pilot_must_jump.emit()
	# Already in the wormhole: it will not enter it again
	if wormhole.overlaps_body(player):
		_swallow_pilot()

func _on_player_reached_wormhole():
	if _waiting_for_pilot:
		_swallow_pilot()

## The pilot is sucked in like the fleet, then the sector ends
func _swallow_pilot():
	if _pilot_jumping:
		return
	_pilot_jumping = true
	Events.pilot_jumping.emit()
	player.controls_enabled = false
	player.freeze = true
	player.health_system.invulnerable = true
	player.get_node("CollisionShape2D").set_deferred("disabled", true)
	var center = wormhole.global_position
	var tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(player, "global_position", center, PILOT_SWALLOW_DURATION)
	tween.tween_property(player, "rotation", player.rotation + TAU, PILOT_SWALLOW_DURATION)
	tween.tween_property(player.sprites, "scale", Vector2.ONE * SWALLOW_MIN_SCALE, PILOT_SWALLOW_DURATION)
	# Fades out at the very end, instead of staying tiny in the middle of the wormhole
	tween.tween_property(player.sprites, "modulate:a", 0.0, PILOT_SWALLOW_DURATION * 0.3) \
		.set_delay(PILOT_SWALLOW_DURATION * 0.7)
	tween.chain().tween_callback(Events.convoy_reached_wormhole.emit)

## Sends the horde's waves whose share of the civilians is through
func _trigger_horde():
	if _mothership_jumping or _evacuating_civilians == 0:
		return
	var through = 1.0 - float(_civilians().size()) / _evacuating_civilians
	while not _horde.is_empty() and through >= _horde[0].at_progress:
		_trigger_event(_horde.pop_front())

func _check_evacuation_done():
	if not _evacuating or _mothership_jumping or not _civilians().is_empty():
		return
	_mothership_jumping = true
	if mothership_jump_message != "":
		Events.radio_message.emit(mothership_jump_message)
	mother_ship.behavior.target_position = wormhole.global_position
	mother_ship.boost_speed(EVACUATION_SPEED_BOOST)
	# Already in the wormhole: it will not enter it again
	if wormhole.overlaps_body(mother_ship):
		_on_ship_entered_wormhole(mother_ship)

func _swallow(ship: Node2D, on_swallowed: Callable):
	var velocity = ship.velocity
	ship.enter_wormhole()
	_swallowing.append({
		"ship": ship,
		"velocity": velocity,
		"start_distance": maxf(ship.global_position.distance_to(wormhole.global_position), 60.0),
		"on_swallowed": on_swallowed,
		"time": 0.0,
	})

func _update_swallowing(delta: float):
	var center = wormhole.global_position
	for entry in _swallowing.duplicate():
		# Gone while being swallowed: nothing left to move
		if not is_instance_valid(entry.ship):
			_swallowing.erase(entry)
			_trigger_horde()
			_check_evacuation_done()
			continue
		var ship: Node2D = entry.ship
		var to_center = center - ship.global_position
		var distance = to_center.length()
		var speed = minf(entry.velocity.length() + SWALLOW_ACCELERATION * delta, SWALLOW_MAX_SPEED)
		entry.time += delta
		# Reached the center (or circling around it for too long)
		if distance <= maxf(speed * delta, 12.0) or entry.time > SWALLOW_MAX_DURATION:
			_swallowing.erase(entry)
			ship.global_position = center
			entry.on_swallowed.call()
			continue
		var direction = entry.velocity.normalized() if entry.velocity.length() > 1.0 else to_center / distance
		direction = direction.slerp(to_center / distance, 1.0 - exp(-SWALLOW_TURN_RATE * delta))
		entry.velocity = direction * speed
		ship.global_position += entry.velocity * delta
		ship.rotation = lerp_angle(ship.rotation, direction.angle(), 1.0 - exp(-10.0 * delta))
		ship.scale = Vector2.ONE * clampf(distance / entry.start_distance, SWALLOW_MIN_SCALE, 1.0)

## Brings back the ships that went through. Game then lines them up in the next sector (see welcome_fleet).
func restore_jumped_ships():
	for ship in get_tree().get_nodes_in_group("jumped"):
		ship.unpark()
	mother_ship.unpark()

## Replaces the fleet of the scene, only a mothership, by the one coming from the previous sector:
## it starts from the same spot, in formation, heading for this sector's wormhole.
## Called before the sector enters the tree.
func welcome_fleet(fleet: Node2D):
	var scene_fleet: Node2D = get_node("Flock")
	fleet.position = scene_fleet.position
	fleet.get_node("MotherShip").position = scene_fleet.get_node("MotherShip").position
	remove_child(scene_fleet)
	scene_fleet.queue_free()
	add_child(fleet)
	line_up_fleet()

## Puts the fleet in formation behind the mothership. Works before the sector enters the tree.
func line_up_fleet():
	fleet_formation.line_up(get_node("Flock"), _heading_to_wormhole())

func _heading_to_wormhole() -> Vector2:
	var fleet: Node2D = get_node("Flock")
	return (get_node("Wormhole").position - fleet.position - fleet.get_node("MotherShip").position).normalized()

func get_global_position_to_fleet_proportion(node: Node2D) -> float:
	return mother_ship.get_global_position_to_fleet_proportion(node)
