class_name HyperspaceArrival

## The pilot drops out of light speed behind the fleet and streaks along its side,
## slowing down until it reaches its spot: on the way, the camera sweeps over
## the whole fleet. The ship is a stretched, glowing streak at full speed,
## and takes its shape back as it brakes.

## How long the flight takes, from the drop out of light speed to the ship's spot
const DURATION = 2.2
## Where the flight starts: this far behind the last ship of the fleet,
## between these distances from the ship's spot
const MARGIN_BEHIND = 500.0
const MIN_DISTANCE = 1200.0
const MAX_DISTANCE = 4000.0
## At full speed, the ship is a streak of light stretched along its way
const STREAK_STRETCH = Vector2(3.0, 0.3)
const GLOW = 3.0
## The ship takes its shape back over the end of the flight, from this fraction of it
const SHAPE_BACK_FROM = 0.5
## The light trail left behind the ship: its look and its fading out live in its scene
const TRAIL_SCENE = preload("res://environment/hyperspace/HyperspaceTrail.tscn")
const TRAIL_LENGTH = 900.0

## The ship's spot is moved aside, to this distance from the fleet's ships, across its heading:
## it flies along the fleet instead of through it, and doesn't land in the middle of the ships
const SIDE_MARGIN = 150.0

## `destination` moved across `heading`, on the side of `ships` where the move is shortest,
## until it is SIDE_MARGIN away from all of them
static func beside(destination: Vector2, heading: Vector2, ships: Array) -> Vector2:
	var across = heading.orthogonal()
	var best = destination
	var best_shift = INF
	for side in [1.0, -1.0]:
		var reach = 0.0
		for ship in ships:
			reach = maxf(reach, (ship.global_position - destination).dot(across) * side)
		var shift = reach + SIDE_MARGIN
		if shift < best_shift:
			best_shift = shift
			best = destination + across * side * shift
	return best

## Where the flight starts so that it goes over every one of `ships` on its way
## to `destination`, heading along `heading`
static func start_point(destination: Vector2, heading: Vector2, ships: Array) -> Vector2:
	var behind = 0.0
	for ship in ships:
		behind = maxf(behind, (destination - ship.global_position).dot(heading))
	return destination - heading * clampf(behind + MARGIN_BEHIND, MIN_DISTANCE, MAX_DISTANCE)

## Puts the ship at the start of its flight, as a streak of light
static func prepare(ship: Node2D, visual: CanvasItem, origin: Vector2, visual_scale := Vector2.ONE):
	ship.global_position = origin
	visual.scale = visual_scale * STREAK_STRETCH
	visual.modulate = Color.WHITE * GLOW

## Flies the ship from where it is (see prepare) to `destination`.
## Returns once the ship is there, with `visual` back at `visual_scale`.
static func play(ship: Node2D, visual: CanvasItem, destination: Vector2, parent: Node, visual_scale := Vector2.ONE):
	var origin = ship.global_position
	var heading = (destination - origin).normalized()

	# Under the fleet's ships
	var trail: Line2D = TRAIL_SCENE.instantiate()
	trail.points = [origin, origin]
	parent.add_child(trail)

	var fly = func(progress: float):
		if not is_instance_valid(ship):
			return
		var position = origin.lerp(destination, progress)
		ship.global_position = position
		var tail_distance = minf(origin.distance_to(position), TRAIL_LENGTH)
		trail.points = [position - heading * tail_distance, position]

	# Driven by the parent: the ship itself may be paused during its flight
	var flight = parent.create_tween().set_parallel()
	flight.tween_method(fly, 0.0, 1.0, DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var shape_back_duration = DURATION * (1.0 - SHAPE_BACK_FROM)
	flight.tween_property(visual, "scale", visual_scale, shape_back_duration) \
		.set_delay(DURATION * SHAPE_BACK_FROM).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	flight.tween_property(visual, "modulate", Color.WHITE, shape_back_duration) \
		.set_delay(DURATION * SHAPE_BACK_FROM).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await flight.finished

	trail.get_node("AnimationPlayer").play(&"fade")
