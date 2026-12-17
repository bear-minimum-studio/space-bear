extends "res://hud/AttackedShipsIndicator/AttackedShipsIndicator.gd"

## Warns about enemies outside of the screen: an arrow on the screen edge toward them,
## with a small spiky mark behind it. Enemies in the same direction share one warning,
## bigger when there are more of them. The closer they get, the bigger and the faster it blinks.

const WARNING_COLOR = Color(1.0, 0.2, 0.25)
const MARK_COLOR = Color(0.85, 0.15, 0.35)
const MARK_RADIUS = 4.0
const MARK_SPIKES = 6
## Beyond that distance from the screen, in world units, enemies are not worth a warning yet
const WARNING_RANGE = 1800.0
const MAX_PROXIMITY_SCALE = 1.6
const WARNING_BLINK_SPEED = 6.0

const ENEMY_GROUP = "enemy"

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	arrow_color = WARNING_COLOR

func _process(delta):
	_time += delta
	queue_redraw()

func _draw():
	var screen = Rect2(Vector2.ZERO, size)
	var inner_screen = screen.grow(-EDGE_MARGIN)
	var center = screen.get_center()
	var canvas_transform = get_viewport().get_canvas_transform()
	var screen_in_world = canvas_transform.affine_inverse() * screen

	# bucket index -> {closeness of the closest enemy in that direction, from 0 to 1, count}
	var groups = {}
	for enemy in get_tree().get_nodes_in_group(ENEMY_GROUP):
		if not enemy is Node2D or enemy.is_queued_for_deletion():
			continue
		var on_screen = canvas_transform * enemy.global_position
		if screen.has_point(on_screen):
			continue
		var distance = _distance_to_rect(enemy.global_position, screen_in_world)
		if distance > WARNING_RANGE:
			continue
		var bucket = _direction_bucket((on_screen - center).normalized())
		var group = groups.get(bucket, {"closeness": 0.0, "count": 0})
		group.closeness = maxf(group.closeness, 1.0 - distance / WARNING_RANGE)
		group.count += 1
		groups[bucket] = group

	for bucket in groups:
		var group = groups[bucket]
		var direction = Vector2.RIGHT.rotated(bucket * TAU / DIRECTION_BUCKETS)
		var count_scale = minf(1.0 + SCALE_PER_EXTRA_SHIP * (group.count - 1), MAX_GROUP_SCALE)
		var arrow_scale = lerpf(1.0, MAX_PROXIMITY_SCALE, group.closeness) * count_scale
		var blink_speed = WARNING_BLINK_SPEED * (1.0 + group.closeness)
		var alpha = 0.7 + 0.3 * sin(_time * blink_speed)
		var tip = _move_out_of_hud_panels(_project_on_rect_edge(center, direction, inner_screen), inner_screen,
			(ARROW_LENGTH + MARK_RADIUS * 2.0 + 2.0) * arrow_scale)
		_draw_arrow(tip, direction, arrow_scale, alpha)
		_draw_mark(tip - direction * (ARROW_LENGTH + MARK_RADIUS + 2.0) * arrow_scale, arrow_scale, alpha)

## A small spiky star, like the enemies' hulls
func _draw_mark(mark_center: Vector2, mark_scale: float, alpha: float):
	var points = PackedVector2Array()
	for i in MARK_SPIKES * 2:
		var radius = MARK_RADIUS * (1.0 if i % 2 == 0 else 0.55) * mark_scale
		points.append(mark_center + Vector2.from_angle(i * PI / MARK_SPIKES - PI / 2) * radius)
	var outline = PackedVector2Array(points)
	outline.append(points[0])
	draw_colored_polygon(points, Color(MARK_COLOR, alpha))
	draw_polyline(outline, Color(OUTLINE_COLOR, alpha), 1.0)

func _distance_to_rect(point: Vector2, rect: Rect2) -> float:
	return (point.clamp(rect.position, rect.end) - point).length()
