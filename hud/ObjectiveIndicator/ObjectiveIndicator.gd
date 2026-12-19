extends "res://hud/AttackedShipsIndicator/AttackedShipsIndicator.gd"

## Points at what the pilot is looking for outside of the screen: an arrow on the screen edge
## toward the stranded ships waiting to be brought back, with the silhouette of the closest one behind it,
## and toward the rift once it is open, with a small ring behind it. Calmer than the warnings:
## friendly colors, a slow pulse.

const STRANDED_COLOR = Color(0.55, 1.0, 0.85)
const RIFT_COLOR = Color(0.8, 0.45, 1.0)
## Brightens the sprite, which is dark once tiny
const SILHOUETTE_TINT = Color(1.4, 1.8, 1.6)
## Size of the silhouette, its longest side, in screen pixels
const SILHOUETTE_SIZE = 11.0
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
	var alpha = 0.75 + 0.25 * sin(_time * PULSE_SPEED)

	_draw_rift(screen, inner_screen, center, canvas_transform, alpha)

	# bucket index -> {closest ship in that direction, its distance, count}
	var groups = {}
	for ship in get_tree().get_nodes_in_group(FleetRegroup.STRANDED_GROUP):
		if not ship is Node2D or ship.is_queued_for_deletion():
			continue
		var on_screen = canvas_transform * ship.global_position
		if screen.has_point(on_screen):
			continue
		var bucket = _direction_bucket((on_screen - center).normalized())
		var distance = on_screen.distance_to(center)
		var group = groups.get(bucket, {"ship": null, "distance": INF, "count": 0})
		if distance < group.distance:
			group.distance = distance
			group.ship = ship
		group.count += 1
		groups[bucket] = group

	arrow_color = STRANDED_COLOR
	for bucket in groups:
		var group = groups[bucket]
		var direction = Vector2.RIGHT.rotated(bucket * TAU / DIRECTION_BUCKETS)
		var arrow_scale = minf(1.0 + SCALE_PER_EXTRA_SHIP * (group.count - 1), MAX_GROUP_SCALE)
		var mark_radius = SILHOUETTE_SIZE / 2.0
		var tip = _move_out_of_hud_panels(_project_on_rect_edge(center, direction, inner_screen), inner_screen,
			(ARROW_LENGTH + mark_radius * 2.0 + 2.0) * arrow_scale)
		_draw_arrow(tip, direction, arrow_scale, alpha)
		_draw_silhouette(group.ship, tip - direction * (ARROW_LENGTH + mark_radius + 2.0) * arrow_scale, arrow_scale, alpha)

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

## The ship's own sprite, small and tinted, facing up like in the fleet
func _draw_silhouette(ship: Node2D, silhouette_center: Vector2, silhouette_scale: float, alpha: float):
	var sprite = ship.get_node_or_null("Ship") as Sprite2D
	if sprite == null or sprite.texture == null:
		return
	var texture = sprite.texture
	var texture_size = texture.get_size()
	var fit = SILHOUETTE_SIZE * silhouette_scale / maxf(texture_size.x, texture_size.y)
	draw_set_transform(silhouette_center, 0.0, Vector2.ONE * fit)
	draw_texture(texture, -texture_size / 2, Color(SILHOUETTE_TINT, alpha))
	draw_set_transform(Vector2.ZERO)
