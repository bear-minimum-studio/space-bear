extends Node
class_name SectorEventSpawner

## Makes the events of its sector happen: the commander's message, the enemies, the drifting asteroids.
## The world and the evacuation decide when (see SectorEvent).

## Enemy waves never show up closer to the wormhole than this, along the route
const MIN_SPAWN_DISTANCE_BEFORE_WORMHOLE = 400.0
## Enemies flying in show up out of sight: that far out of the screen, in screen proportion,
## and that far from every ship of the fleet, which the player may be about to look at
const SPAWN_SCREEN_MARGIN = 0.08
const SPAWN_FLEET_DISTANCE = 700.0
## Where they would be seen, they show up further away, by steps of this, this many times at most
const SPAWN_STEP = 100.0
const SPAWN_MAX_STEPS = 40
const ASTEROID_SCENE = preload("res://world/asteroids/Asteroid.tscn")
## Enemies jumping in come out one after the other
const WARP_IN_STAGGER = 0.5
## Their wormholes open on screen, at least this far from its edges, in screen proportion
const WARP_IN_SCREEN_MARGIN = 0.12
## They come out a bit further from the fleet than the distance they fight at
const WARP_IN_CLEARANCE = 1.1
## Where the fleet is in the way, the wormhole moves around the screen by steps of this angle,
## then further out by steps of this proportion of the screen
const WARP_IN_ANGLE_STEP = TAU / 24.0
const WARP_IN_SCREEN_STEP = 0.2
## The meteors pass at least that far from the ships waiting for the pilot, from center to center,
## and the ones moved aside for that are spread over that much, not all on the same line
const STRANDED_CLEARANCE = 130.0
const STRANDED_DETOUR_SPREAD = 200.0

@onready var world: AbstractWorld = get_parent()
## By event: the enemies must be made to know their speed
var _flight_times = {}

## Everything the event holds, at once
func trigger(event: SectorEvent):
	if event.message != "":
		world.bark(event.message)
	_spawn_wave(event)
	_spawn_drifting_asteroids(event)

## How long the first enemies of the wave take to reach the fleet, once it is sent
func flight_time(event: SectorEvent) -> float:
	if event.warp_in:
		return 0.0
	if not _flight_times.has(event):
		var times = event.enemies.map(func(scene):
			var enemy = scene.instantiate()
			var time = world.fleet_alert.flight_time(enemy, event.distance)
			enemy.free()
			return time)
		_flight_times[event] = times.min()
	return _flight_times[event]

## Who the waves come at: the mothership, or the pilot once the fleet is through the wormhole
func wave_target() -> Node2D:
	return world.player if world.evacuation.is_waiting_for_pilot() else world.mother_ship

func _event_direction(event: SectorEvent) -> Vector2:
	return direction_vector(event.direction, world.route_heading)

static func direction_vector(direction: SectorEvent.Direction, heading: Vector2) -> Vector2:
	return {
		SectorEvent.Direction.AHEAD: heading,
		SectorEvent.Direction.BEHIND: -heading,
		SectorEvent.Direction.LEFT: heading.orthogonal(),
		SectorEvent.Direction.RIGHT: -heading.orthogonal(),
	}[direction]

## Nothing comes out from beyond the wormhole
func _before_wormhole(point: Vector2) -> Vector2:
	# No wormhole ahead yet
	if not world.has_wormhole_ahead():
		return point
	var beyond_wormhole = (point - world.wormhole.global_position).dot(world.route_heading) + MIN_SPAWN_DISTANCE_BEFORE_WORMHOLE
	if beyond_wormhole > 0.0:
		point -= world.route_heading * beyond_wormhole
	return point

func _spawn_wave(event: SectorEvent):
	if event.enemies.is_empty() or world.mother_ship == null:
		return

	var direction = _event_direction(event)
	var places = _places_out_of_sight(event, direction) if not event.warp_in else []
	for i in event.enemies.size():
		var enemy = event.enemies[i].instantiate()
		enemy.strengthen(world.enemy_strength)
		if places.is_empty():
			_warp_in_enemy(enemy, _warp_in_angle(direction, i, event.enemies.size()), i * WARP_IN_STAGGER)
			continue
		world.enemies.add_child(enemy)
		enemy.global_position = places[i]
		enemy.rotation = (-direction).angle()

## Where the enemies of the wave show up, side by side: at the event's distance, or further away
## if the player would see them appear out of nowhere there. The one they come at may be away from its fleet.
## Empty when there is no such place, right in front of the wormhole: they have to jump in.
func _places_out_of_sight(event: SectorEvent, direction: Vector2) -> Array[Vector2]:
	var center = _before_wormhole(wave_target().global_position + direction * event.distance)
	var places: Array[Vector2] = []
	for i in event.enemies.size():
		var offset = (i - (event.enemies.size() - 1) / 2.0) * event.spacing
		places.append(center + direction.orthogonal() * offset + Vector2.from_angle(randf() * TAU) * randf() * event.scatter)
	for step in SPAWN_MAX_STEPS:
		if places.all(_is_out_of_sight):
			return places
		center += direction * SPAWN_STEP
		if _before_wormhole(center).distance_to(center) > 1.0:
			break
		for i in places.size():
			places[i] += direction * SPAWN_STEP
	return []

func _is_on_screen(place: Vector2) -> bool:
	var from_center = (place - world.camera.get_screen_center_position()).abs()
	var half_size = _half_screen(-SPAWN_SCREEN_MARGIN)
	return from_center.x < half_size.x and from_center.y < half_size.y

func _is_out_of_sight(place: Vector2) -> bool:
	return not _is_on_screen(place) \
		and ([world.mother_ship] + world.civilians()).all(func(ship):
			return ship.global_position.distance_to(place) >= SPAWN_FLEET_DISTANCE)

## Enemies jumping in come out spread around the screen, so that their wormholes don't pile up:
## the first ones on the event's side, the others all around
func _warp_in_angle(direction: Vector2, index: int, count: int) -> float:
	return direction.angle() + (index - (count - 1) / 2.0) * TAU / maxi(count, 1)

## Where the wormhole opens: on screen, so that the player sees the enemy come out, as close to that angle
## as possible without the enemy coming closer to the fleet than `clearance`.
## Off screen only when the fleet takes the whole screen.
func _warp_in_origin(angle: float, clearance: float) -> Vector2:
	var center = world.camera.get_screen_center_position()
	var half_size = _half_screen(WARP_IN_SCREEN_MARGIN)
	var reach = 1.0
	while true:
		for i in roundi(TAU / WARP_IN_ANGLE_STEP):
			# On one side, then on the other, further and further
			@warning_ignore("integer_division")
			var turned = angle + (i + 1) / 2 * (1 if i % 2 == 0 else -1) * WARP_IN_ANGLE_STEP
			var origin = center + Vector2.from_angle(turned) * half_size * reach
			if _is_clear_of_fleet(origin, _warp_in_destination(origin), clearance):
				return origin
		reach += WARP_IN_SCREEN_STEP
	return center

func _warp_in_destination(origin: Vector2) -> Vector2:
	return origin + origin.direction_to(wave_target().global_position) * WarpArrival.DISTANCE

## Whether an enemy flying out of a wormhole stays that far from every ship, which keep moving meanwhile
func _is_clear_of_fleet(origin: Vector2, destination: Vector2, clearance: float) -> bool:
	var duration = WarpArrival.OPEN_DURATION + WarpArrival.EMERGE_DURATION
	return ([world.mother_ship] + world.civilians()).all(func(ship):
		var ship_position = ship.global_position
		var closest = Geometry2D.get_closest_points_between_segments(
			origin, destination, ship_position, ship_position + ship.velocity * duration)
		return closest[0].distance_to(closest[1]) >= clearance)

## The enemy comes out of a small wormhole, headed for the fleet. It can't act
## nor be hurt until it is out.
func _warp_in_enemy(enemy: AbstractShip, angle: float, delay: float):
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	if world.mother_ship == null:
		enemy.queue_free()
		return
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	world.enemies.add_child(enemy)
	# Known once it is in the tree
	var clearance = enemy.behavior.distance_to_target * WARP_IN_CLEARANCE if enemy.behavior is TargetShipBehavior else 0.0
	var origin = _warp_in_origin(angle, clearance)
	var destination = _warp_in_destination(origin)
	enemy.global_position = destination
	enemy.rotation = origin.angle_to_point(destination)
	var ui = enemy.get_node("UI")
	ui.visible = false
	enemy.health_system.invulnerable = true

	await WarpArrival.play(enemy, enemy, destination, world)
	if not is_instance_valid(enemy):
		return
	enemy.process_mode = Node.PROCESS_MODE_INHERIT
	enemy.health_system.invulnerable = false
	ui.visible = true

## A cloud of asteroids drifting toward the route, timed to cross it right where the fleet will be
func _spawn_drifting_asteroids(event: SectorEvent):
	if event.drifting_asteroids <= 0 or world.mother_ship == null:
		return

	var direction = _event_direction(event)
	var travel_time = event.asteroid_distance / event.asteroid_speed
	var meeting_point = _fleet_place(event.asteroid_aim_along_fleet, travel_time)
	var center = meeting_point + direction * event.asteroid_distance
	for i in event.drifting_asteroids:
		var asteroid = ASTEROID_SCENE.instantiate()
		asteroid.resize(event.asteroid_scale)
		var along_route = (i - (event.drifting_asteroids - 1) / 2.0) / maxf(event.drifting_asteroids - 1, 1) * event.asteroid_spread
		# Staggered, so that they don't arrive as a wall
		var behind = randf_range(0.0, event.asteroid_distance * 0.35)
		world.asteroids.add_child(asteroid)
		if event.asteroid_ore > 0:
			asteroid.kill_bonus = event.asteroid_ore
		asteroid.global_position = _past_stranded_ships(center + world.route_heading * along_route + direction * behind, direction)
		for step in SPAWN_MAX_STEPS:
			if not _is_on_screen(asteroid.global_position):
				break
			asteroid.global_position += direction * SPAWN_STEP
		asteroid.drift(-direction * event.asteroid_speed * randf_range(0.85, 1.15))

## The nearest place, sideways, from which a rock flying along that direction meets no ship waiting for the pilot
func _past_stranded_ships(place: Vector2, direction: Vector2) -> Vector2:
	var side = direction.orthogonal()
	# Where the ships are sideways: {at, reach}
	var blocked = []
	for node in world.get_children():
		if node is StrandedShips:
			for footprint in node.footprints():
				blocked.append({"at": footprint.center.dot(side), "reach": footprint.radius + STRANDED_CLEARANCE})
	var is_free = func(at): return blocked.all(func(ship): return absf(at - ship.at) >= ship.reach - 0.1)

	var wanted = place.dot(side)
	if is_free.call(wanted):
		return place
	var best = INF
	for ship in blocked:
		for way in [-1.0, 1.0]:
			var edge = ship.at + ship.reach * way
			if is_free.call(edge) and absf(edge - wanted) < absf(best - wanted):
				var further = edge + randf() * STRANDED_DETOUR_SPREAD * way
				best = further if is_free.call(further) else edge
	return place + side * (best - wanted)

## Where that part of the convoy will be by then, from its head (0) to its tail (1)
func _fleet_place(along_fleet: float, seconds: float) -> Vector2:
	var heading = world.route_heading
	if not world.evacuation.is_active or world.civilians().is_empty():
		return _before_wormhole(world.mother_ship.global_position + heading * world.mother_ship.speed * seconds) \
			- heading * _convoy_length() * along_fleet
	# The mothership is not at its head anymore: only the civilians count
	var ships = world.civilians()
	ships.sort_custom(func(a, b): return a.global_position.dot(heading) > b.global_position.dot(heading))
	var ship = ships[roundi((ships.size() - 1) * along_fleet)]
	return _before_wormhole(ship.global_position + heading * ship.speed * seconds)

## How far the last civilian trails behind the mothership, along the route
func _convoy_length() -> float:
	var length = 0.0
	for ship in world.civilians():
		length = maxf(length, (world.mother_ship.global_position - ship.global_position).dot(world.route_heading))
	return length

## Half of what the camera shows, without the margins, in world units
func _half_screen(margin: float) -> Vector2:
	return get_viewport().get_visible_rect().size / world.camera.zoom / 2.0 * (1.0 - margin * 2.0)
