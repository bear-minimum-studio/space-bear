extends "res://hud/AttackedShipsIndicator/AttackedShipsIndicator.gd"

## Warns about drifting asteroids coming from outside of the screen:
## an arrow around the pilot, toward each of them, with a small asteroid behind it.
## The closer they get, the bigger and the faster it blinks.

const WARNING_COLOR = Color(1.0, 0.7, 0.2)
const ROCK_TEXTURE = preload("res://asteroids/asteroide1.png")
## Size of the rock, in screen pixels
const ROCK_SIZE = 9.0
## Beyond that distance from the screen, in world units, asteroids are not worth a warning yet
const WARNING_RANGE = 2500.0
const MAX_PROXIMITY_SCALE = 1.7
const WARNING_BLINK_SPEED = 6.0

const ASTEROID_GROUP = "drifting-asteroids"

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	arrow_color = WARNING_COLOR

func _process(delta):
	_time += delta
	queue_redraw()

func _draw():
	var screen = Rect2(Vector2.ZERO, size)
	var center = _ring_center()
	var canvas_transform = get_viewport().get_canvas_transform()
	var screen_in_world = canvas_transform.affine_inverse() * screen

	# bucket index -> closeness of the closest asteroid in that direction, from 0 to 1
	var groups = {}
	for asteroid in get_tree().get_nodes_in_group(ASTEROID_GROUP):
		var on_screen = canvas_transform * asteroid.global_position
		if screen.has_point(on_screen):
			continue
		# Only the ones coming toward the screen
		if asteroid.linear_velocity.dot(screen_in_world.get_center() - asteroid.global_position) <= 0.0:
			continue
		var distance = _distance_to_rect(asteroid.global_position, screen_in_world)
		if distance > WARNING_RANGE:
			continue
		var bucket = _direction_bucket((on_screen - center).normalized())
		groups[bucket] = maxf(groups.get(bucket, 0.0), 1.0 - distance / WARNING_RANGE)

	for bucket in groups:
		var closeness = groups[bucket]
		var direction = Vector2.RIGHT.rotated(bucket * TAU / DIRECTION_BUCKETS)
		var arrow_scale = lerpf(1.0, MAX_PROXIMITY_SCALE, closeness)
		var blink_speed = WARNING_BLINK_SPEED * (1.0 + closeness)
		var alpha = 0.7 + 0.3 * sin(_time * blink_speed)
		var tip = _ring_tip(center, direction)
		_draw_arrow(tip, direction, arrow_scale, alpha)
		_draw_icon(ROCK_TEXTURE, tip - direction * (ARROW_LENGTH * arrow_scale + ROCK_SIZE / 2.0 + 1.0), ROCK_SIZE, alpha)

func _distance_to_rect(point: Vector2, rect: Rect2) -> float:
	return (point.clamp(rect.position, rect.end) - point).length()
