extends Control

## Draws arrows on the screen edges pointing at fleet ships that are
## under attack outside of the screen.
## Ships visible on screen already show their own "!" marker.

## How long a ship is considered under attack after being hurt
const ATTACK_DISPLAY_DURATION = 2.0
## Distance between the arrows and the screen edges
const EDGE_MARGIN = 10.0
const ARROW_LENGTH = 9.0
const ARROW_WIDTH = 8.0
const MOTHERSHIP_SCALE = 1.5
## Ships in the same direction share one arrow, bigger when there are more of them
const DIRECTION_BUCKETS = 24
const SCALE_PER_EXTRA_SHIP = 0.15
const MAX_GROUP_SCALE = 1.6
## Space kept between arrows and HUD panels
const HUD_PANEL_MARGIN = 4.0
const COLOR = Color(1.0, 0.25, 0.35)
const OUTLINE_COLOR = Color(0.156863, 0.0509804, 0.215686)
const BLINK_SPEED = 8.0

## HUD panels the arrows must not cover
@export var hud_panels: Array[Control] = []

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
	var inner_screen = screen.grow(-EDGE_MARGIN)
	var center = screen.get_center()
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
			_draw_arrow_towards(direction, center, inner_screen, MOTHERSHIP_SCALE, alpha)
			continue
		var bucket = _direction_bucket(direction)
		groups[bucket] = groups.get(bucket, 0) + 1

	for bucket in groups:
		var direction = Vector2.RIGHT.rotated(bucket * TAU / DIRECTION_BUCKETS)
		var group_scale = min(1.0 + SCALE_PER_EXTRA_SHIP * (groups[bucket] - 1), MAX_GROUP_SCALE)
		_draw_arrow_towards(direction, center, inner_screen, group_scale, alpha)

func _direction_bucket(direction: Vector2) -> int:
	return int(round(direction.angle() / TAU * DIRECTION_BUCKETS)) % DIRECTION_BUCKETS

func _draw_arrow_towards(direction: Vector2, center: Vector2, inner_screen: Rect2, arrow_scale: float, alpha: float):
	var tip = _project_on_rect_edge(center, direction, inner_screen)
	tip = _move_out_of_hud_panels(tip, inner_screen)
	_draw_arrow(tip, direction, arrow_scale, alpha)

## Point where a ray from the center of the rect, going in direction, exits it
func _project_on_rect_edge(from: Vector2, direction: Vector2, rect: Rect2) -> Vector2:
	var half_size = rect.size / 2
	var scale_x = half_size.x / abs(direction.x) if direction.x != 0 else INF
	var scale_y = half_size.y / abs(direction.y) if direction.y != 0 else INF
	return from + direction * min(scale_x, scale_y)

## Slide the point along the screen edge it sits on until it leaves every HUD panel,
## with that much more room around them, for what is drawn behind the arrow
func _move_out_of_hud_panels(point: Vector2, inner_screen: Rect2, extra_margin := 0.0) -> Vector2:
	var is_on_horizontal_edge = is_equal_approx(point.y, inner_screen.position.y) \
		or is_equal_approx(point.y, inner_screen.end.y)
	for panel in hud_panels:
		if not panel.is_visible_in_tree():
			continue
		var panel_rect = panel.get_global_rect().grow(HUD_PANEL_MARGIN + extra_margin)
		if not panel_rect.has_point(point):
			continue
		if is_on_horizontal_edge:
			var before = panel_rect.position.x
			var after = panel_rect.end.x
			point.x = before if point.x - before < after - point.x and before > inner_screen.position.x else after
		else:
			var before = panel_rect.position.y
			var after = panel_rect.end.y
			point.y = before if point.y - before < after - point.y and before > inner_screen.position.y else after
	return point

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
