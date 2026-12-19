extends "res://hud/AttackedShipsIndicator/AttackedShipsIndicator.gd"

## Points at what the pilot is looking for outside of the screen: an arrow on the screen edge
## toward the stranded ships waiting to be brought back, with a friendly ship behind it. Ships close
## to each other share one arrow, with their number next to it.
## and toward the rift once it is open, with a small ring behind it. Calmer than the warnings:
## friendly colors, a slow pulse.

const STRANDED_COLOR = Color(0.55, 1.0, 0.85)
const RIFT_COLOR = Color(0.8, 0.45, 1.0)
## The same icon for every stranded ship: it only tells that friends wait there, not which ship.
## A small ship facing up, in screen pixels around its center.
const FRIEND_ICON = [
	Vector2(0, -5), Vector2(1.5, -1.5), Vector2(4.5, 3), Vector2(1.5, 2),
	Vector2(0, 4), Vector2(-1.5, 2), Vector2(-4.5, 3), Vector2(-1.5, -1.5),
]
const ICON_SIZE = 10.0
## Stranded ships closer than that to each other, in world units, are one group, with one arrow
const CLUSTER_RADIUS = 500.0
## Groups whose arrows would be closer than that on the screen edge, in radians, share one
const MERGE_ANGLE = deg_to_rad(18.0)
const COUNT_FONT_SIZE = 10
const COUNT_BADGE_RADIUS = 5.0
const RING_RADIUS = 4.0
const RIFT_SCALE = 1.4
const PULSE_SPEED = 3.0

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)

func _process(delta):
	_time += delta
	queue_redraw()

func _draw():
	var screen = Rect2(Vector2.ZERO, size)
	var inner_screen = screen.grow(-EDGE_MARGIN)
	var center = screen.get_center()
	var canvas_transform = get_viewport().get_canvas_transform()
	var alpha = 0.875 + 0.125 * sin(_time * PULSE_SPEED)

	_draw_rift(screen, inner_screen, center, canvas_transform, alpha)

	var off_screen: Array[Vector2] = []
	for ship in get_tree().get_nodes_in_group(FleetRegroup.STRANDED_GROUP):
		if not ship is Node2D or ship.is_queued_for_deletion():
			continue
		if not screen.has_point(canvas_transform * ship.global_position):
			off_screen.append(ship.global_position)

	arrow_color = STRANDED_COLOR
	for group in _merge_by_direction(_cluster(off_screen), canvas_transform, center):
		var direction: Vector2 = group.direction
		var arrow_scale = minf(1.0 + SCALE_PER_EXTRA_SHIP * (group.count - 1), MAX_GROUP_SCALE)
		var mark_radius = ICON_SIZE / 2.0
		var tip = _move_out_of_hud_panels(_project_on_rect_edge(center, direction, inner_screen), inner_screen,
			(ARROW_LENGTH + mark_radius * 2.0 + 2.0) * arrow_scale + (COUNT_BADGE_RADIUS * 2.0 + 1.0 if group.count > 1 else 0.0))
		_draw_arrow(tip, direction, arrow_scale, alpha)
		var icon_center = tip - direction * (ARROW_LENGTH + mark_radius + 2.0) * arrow_scale
		_draw_friend_icon(icon_center, arrow_scale, alpha)
		if group.count > 1:
			var badge_center = icon_center - direction * (mark_radius * arrow_scale + COUNT_BADGE_RADIUS + 1.0)
			_draw_count(group.count, badge_center, alpha)

## Groups of ships close to each other, chained: [{position (their center), count}]
func _cluster(positions: Array[Vector2]) -> Array:
	var groups = []
	var assigned = {}
	for i in positions.size():
		if assigned.has(i):
			continue
		assigned[i] = true
		var members = [positions[i]]
		var next = 0
		while next < members.size():
			for j in positions.size():
				if not assigned.has(j) and members[next].distance_to(positions[j]) <= CLUSTER_RADIUS:
					assigned[j] = true
					members.append(positions[j])
			next += 1
		var sum = Vector2.ZERO
		for member in members:
			sum += member
		groups.append({"position": sum / members.size(), "count": members.size()})
	return groups

## Groups whose arrows would overlap become one, pointing between them: [{direction, count}]
func _merge_by_direction(groups: Array, canvas_transform: Transform2D, center: Vector2) -> Array:
	var arrows = []
	for group in groups:
		arrows.append({"direction": (canvas_transform * group.position - center).normalized(), "count": group.count})
	var merged = true
	while merged:
		merged = false
		for i in arrows.size():
			for j in range(i + 1, arrows.size()):
				if absf(arrows[i].direction.angle_to(arrows[j].direction)) > MERGE_ANGLE:
					continue
				var total = arrows[i].count + arrows[j].count
				arrows[i].direction = (arrows[i].direction * arrows[i].count \
					+ arrows[j].direction * arrows[j].count).normalized()
				arrows[i].count = total
				arrows.remove_at(j)
				merged = true
				break
			if merged:
				break
	return arrows

func _draw_rift(screen: Rect2, inner_screen: Rect2, center: Vector2, canvas_transform: Transform2D, alpha: float):
	var world = WorldReference.current_world
	if world == null or not is_instance_valid(world) or not world.is_inside_tree():
		return
	var wormhole: Node2D = world.wormhole
	if not wormhole.visible:
		return
	var on_screen = canvas_transform * wormhole.global_position
	if screen.has_point(on_screen):
		return
	arrow_color = RIFT_COLOR
	var direction = (on_screen - center).normalized()
	var tip = _move_out_of_hud_panels(_project_on_rect_edge(center, direction, inner_screen), inner_screen,
		(ARROW_LENGTH + RING_RADIUS * 2.0 + 3.0) * RIFT_SCALE)
	_draw_arrow(tip, direction, RIFT_SCALE, alpha)
	var ring_center = tip - direction * (ARROW_LENGTH + RING_RADIUS + 2.0) * RIFT_SCALE
	var ring_radius = RING_RADIUS * RIFT_SCALE
	draw_arc(ring_center, ring_radius, 0.0, TAU, 20, Color(OUTLINE_COLOR, alpha), 3.0, true)
	draw_arc(ring_center, ring_radius, 0.0, TAU, 20, Color(RIFT_COLOR, alpha), 1.5, true)

## A friendly ship, facing up like in the fleet
func _draw_friend_icon(icon_center: Vector2, icon_scale: float, alpha: float):
	var points = PackedVector2Array()
	for point in FRIEND_ICON:
		points.append(icon_center + point * icon_scale)
	var outline = PackedVector2Array(points)
	outline.append(points[0])
	draw_colored_polygon(points, Color(STRANDED_COLOR, alpha))
	draw_polyline(outline, Color(OUTLINE_COLOR, alpha), 1.0)

## How many ships the arrow stands for, in a small badge
func _draw_count(count: int, badge_center: Vector2, alpha: float):
	var font = get_theme_default_font()
	var text = "%d" % count
	var text_size = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNT_FONT_SIZE)
	var radius = maxf(COUNT_BADGE_RADIUS, text_size.x / 2.0 + 1.5)
	draw_circle(badge_center, radius, Color(OUTLINE_COLOR, alpha * 0.9), true, -1.0, true)
	draw_arc(badge_center, radius, 0.0, TAU, 16, Color(STRANDED_COLOR, alpha), 1.0, true)
	var baseline = badge_center + Vector2(-text_size.x / 2.0,
		(font.get_ascent(COUNT_FONT_SIZE) - font.get_descent(COUNT_FONT_SIZE)) / 2.0)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNT_FONT_SIZE, Color(Color.WHITE, alpha))
