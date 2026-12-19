extends Control

## Draws arrows on a ring around the pilot, pointing at fleet ships that are
## under attack outside of the screen. The other indicators go around the pilot the same way,
## each on its own ring: nothing to dodge on the screen edges, the HUD is never in the way.

## How long a ship is considered under attack after being hurt
const ATTACK_DISPLAY_DURATION = 2.0
const ARROW_LENGTH = 6.0
const ARROW_WIDTH = 5.5
const MOTHERSHIP_SCALE = 1.5
## Ships in the same direction share one arrow, bigger when there are more of them
const DIRECTION_BUCKETS = 24
const SCALE_PER_EXTRA_SHIP = 0.15
const MAX_GROUP_SCALE = 1.6
const COLOR = Color(1.0, 0.25, 0.35)
const OUTLINE_COLOR = Color(0.156863, 0.0509804, 0.215686)
const BLINK_SPEED = 8.0
## Several things in one direction: their icon is drawn that many times at most,
## each one a bit off the one before, like a small pile
const MAX_STACK = 3
const STACK_OFFSET = Vector2(2, -2)
## The icons at the back of a pile are darker
const STACK_BACK_SHADE = 0.6

## From the pilot to the tips of the arrows, in screen pixels. What is drawn behind an arrow
## sits between it and the pilot.
@export var ring_radius = 52.0

var arrow_color = COLOR

## ship -> remaining time under attack
var _attacked_ships = {}
var _time = 0.0

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	Events.ship_hurt.connect(_on_ship_hurt)

func _on_ship_hurt(ship: Node2D):
	if ship.is_in_group("flock"):
		_attacked_ships[ship] = ATTACK_DISPLAY_DURATION

func _process(delta):
	_time += delta
	for ship in _attacked_ships.keys():
		_attacked_ships[ship] -= delta
		if _attacked_ships[ship] <= 0 or not is_instance_valid(ship):
			_attacked_ships.erase(ship)
	queue_redraw()

func _draw():
	var screen = Rect2(Vector2.ZERO, size)
	var center = _ring_center()
	# Blink between full and half opacity
	var alpha = 0.75 + 0.25 * sin(_time * BLINK_SPEED)

	# bucket index -> number of attacked ships in that direction
	var groups = {}
	for ship in _attacked_ships:
		var ship_position = ship.get_global_transform_with_canvas().origin
		if screen.has_point(ship_position):
			continue

		var direction = (ship_position - center).normalized()
		if ship is MotherShip:
			# The mothership always gets its own, bigger arrow
			_draw_arrow(_ring_tip(center, direction), direction, MOTHERSHIP_SCALE, alpha)
			continue
		var bucket = _direction_bucket(direction)
		groups[bucket] = groups.get(bucket, 0) + 1

	for bucket in groups:
		var direction = Vector2.RIGHT.rotated(bucket * TAU / DIRECTION_BUCKETS)
		var group_scale = min(1.0 + SCALE_PER_EXTRA_SHIP * (groups[bucket] - 1), MAX_GROUP_SCALE)
		_draw_arrow(_ring_tip(center, direction), direction, group_scale, alpha)

func _direction_bucket(direction: Vector2) -> int:
	return int(round(direction.angle() / TAU * DIRECTION_BUCKETS)) % DIRECTION_BUCKETS

## The pilot, on the screen: the arrows go around it
func _ring_center() -> Vector2:
	var world = WorldReference.current_world
	if world == null or not is_instance_valid(world) or not world.is_inside_tree():
		return size / 2.0
	return world.player.get_global_transform_with_canvas().origin

## Where the tip of an arrow pointing in that direction goes, on the ring around the pilot.
## On a whole pixel: what is drawn behind the arrow is placed from it, so they all move together, pixel by pixel.
func _ring_tip(center: Vector2, direction: Vector2) -> Vector2:
	return (center + direction * ring_radius).round()

## The texture, fit in a square of that size, centered there. For more than one, a small pile of it.
func _draw_icon(texture: Texture2D, icon_center: Vector2, icon_size: float, alpha: float, count := 1,
		angle := 0.0, tint := Color.WHITE):
	var layers = clampi(count, 1, MAX_STACK)
	var texture_size = texture.get_size()
	var fit = icon_size / maxf(texture_size.x, texture_size.y)
	var start = icon_center - STACK_OFFSET * (layers - 1) / 2.0
	for i in layers:
		var shade = 1.0 if i == layers - 1 else STACK_BACK_SHADE
		draw_set_transform(start + STACK_OFFSET * i, angle, Vector2.ONE * fit)
		draw_texture(texture, -texture_size / 2, Color(tint * shade, alpha))
	draw_set_transform(Vector2.ZERO)

func _draw_arrow(tip: Vector2, direction: Vector2, arrow_scale: float, alpha: float):
	var side = direction.orthogonal()
	var back = tip - direction * ARROW_LENGTH * arrow_scale
	var points = PackedVector2Array([
		tip,
		back + side * ARROW_WIDTH / 2 * arrow_scale,
		back - side * ARROW_WIDTH / 2 * arrow_scale,
	])
	var outline = PackedVector2Array(points)
	outline.append(tip)
	draw_colored_polygon(points, Color(arrow_color, alpha))
	draw_polyline(outline, Color(OUTLINE_COLOR, alpha), 1.0)
