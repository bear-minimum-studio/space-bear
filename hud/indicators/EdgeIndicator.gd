extends Control
class_name EdgeIndicator

## Base of the indicators that point at things outside of the screen: arrows on a ring
## around the pilot, each indicator on its own ring. Nothing to dodge on the screen edges,
## the HUD is never in the way. Behind an arrow, between it and the pilot, an icon can say what it points at.
## Subclasses draw in _draw with the helpers below; this redraws every frame.

const ARROW_LENGTH = 6.0
const ARROW_WIDTH = 5.5
## Things in the same direction share one arrow
const DIRECTION_BUCKETS = 24
## Several things in one direction: their icon is drawn that many times at most,
## each one a bit off the one before, like a small pile
const MAX_STACK = 3
const STACK_OFFSET = Vector2(2, -2)
## The icons at the back of a pile are darker
const STACK_BACK_SHADE = 0.6
## The icons sit on a dark badge, wider than them by that much:
## without it they look like small ships flying there
const BADGE_MARGIN = 2.5
const BADGE_OPACITY = 0.85

## From the pilot to the tips of the arrows, in screen pixels
@export var ring_radius = 52.0
@export var arrow_color = Color(1.0, 0.25, 0.35)
@export var outline_color = Color(0.156863, 0.0509804, 0.215686)

var _time = 0.0

func _process(delta):
	_time += delta
	queue_redraw()

func _direction_bucket(direction: Vector2) -> int:
	return int(round(direction.angle() / TAU * DIRECTION_BUCKETS)) % DIRECTION_BUCKETS

## The direction of a bucket, from the pilot
func _bucket_direction(bucket: int) -> Vector2:
	return Vector2.RIGHT.rotated(bucket * TAU / DIRECTION_BUCKETS)

## The pilot, on the screen: the arrows go around it
func _ring_center() -> Vector2:
	var world = WorldReference.current_world
	if world == null or not is_instance_valid(world) or not world.is_inside_tree():
		return size / 2.0
	return world.player.get_global_transform_with_canvas().origin

## Where the tip of an arrow pointing in that direction goes, on the ring around the pilot.
## Not on whole pixels: drawn at the window's resolution, the arrows glide smoothly around the pilot.
func _ring_tip(center: Vector2, direction: Vector2) -> Vector2:
	return center + direction * ring_radius

## Where the icon behind an arrow goes, for an icon of that size
func _behind_arrow(tip: Vector2, direction: Vector2, arrow_scale: float, icon_size: float, gap := 1.0) -> Vector2:
	return tip - direction * (ARROW_LENGTH * arrow_scale + icon_size / 2.0 + BADGE_MARGIN + gap)

## The texture, fit in a square of that size, centered there. For more than one, a small pile of it.
func _draw_icon(texture: Texture2D, icon_center: Vector2, icon_size: float, alpha: float, count := 1,
		angle := 0.0, tint := Color.WHITE, badge_color: Color = arrow_color):
	var layers = clampi(count, 1, MAX_STACK)
	var texture_size = texture.get_size()
	var fit = icon_size / maxf(texture_size.x, texture_size.y)
	var badge_radius = icon_size / 2.0 + BADGE_MARGIN + STACK_OFFSET.x * (layers - 1) / 2.0
	draw_circle(icon_center, badge_radius, Color(outline_color, alpha * BADGE_OPACITY), true, -1.0, true)
	draw_arc(icon_center, badge_radius, 0.0, TAU, 32, Color(badge_color, alpha), 1.0, true)
	var start = icon_center - STACK_OFFSET * (layers - 1) / 2.0
	for i in layers:
		var shade = 1.0 if i == layers - 1 else STACK_BACK_SHADE
		draw_set_transform(start + STACK_OFFSET * i, angle, Vector2.ONE * fit)
		draw_texture(texture, -texture_size / 2, Color(tint * shade, alpha))
	draw_set_transform(Vector2.ZERO)

func _draw_arrow(tip: Vector2, direction: Vector2, arrow_scale: float, alpha: float, color: Color = arrow_color):
	var side = direction.orthogonal()
	var back = tip - direction * ARROW_LENGTH * arrow_scale
	var points = PackedVector2Array([
		tip,
		back + side * ARROW_WIDTH / 2 * arrow_scale,
		back - side * ARROW_WIDTH / 2 * arrow_scale,
	])
	var outline = PackedVector2Array(points)
	outline.append(tip)
	draw_colored_polygon(points, Color(color, alpha))
	draw_polyline(outline, Color(outline_color, alpha), 1.0)

## How far a point is from a rectangle, 0 inside it
func _distance_to_rect(point: Vector2, rect: Rect2) -> float:
	return (point.clamp(rect.position, rect.end) - point).length()
