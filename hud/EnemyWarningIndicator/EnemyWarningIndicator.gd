extends "res://hud/AttackedShipsIndicator/AttackedShipsIndicator.gd"

## Warns about enemies outside of the screen: an arrow on the screen edge toward them,
## with the silhouette of the closest one behind it, coming at the screen. Enemies in the same direction share one warning,
## bigger when there are more of them. The closer they get, the bigger and the faster it blinks.

const WARNING_COLOR = Color(1.0, 0.2, 0.25)
## Brightens the sprite, which is dark once tiny
const SILHOUETTE_COLOR = Color(1.8, 1.0, 1.1)
## Size of the silhouette, its longest side, in screen pixels
const SILHOUETTE_SIZE = 11.0
## Room taken behind the arrow by the silhouette
const MARK_RADIUS = SILHOUETTE_SIZE / 2.0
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

	# bucket index -> {closeness of the closest enemy in that direction, from 0 to 1, that enemy, count}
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
		var group = groups.get(bucket, {"closeness": -1.0, "enemy": null, "count": 0})
		var closeness = 1.0 - distance / WARNING_RANGE
		if closeness > group.closeness:
			group.closeness = closeness
			group.enemy = enemy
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
		_draw_silhouette(group.enemy, tip - direction * (ARROW_LENGTH + MARK_RADIUS + 2.0) * arrow_scale,
			-direction, arrow_scale, alpha)

## The enemy's own sprite, small and tinted, heading for the center of the screen
func _draw_silhouette(enemy: Node2D, silhouette_center: Vector2, heading: Vector2, silhouette_scale: float, alpha: float):
	var sprite = enemy.get_node_or_null("Ship") as Sprite2D
	if sprite == null or sprite.texture == null:
		return
	var texture = sprite.texture
	var texture_size = texture.get_size()
	var fit = SILHOUETTE_SIZE * silhouette_scale / maxf(texture_size.x, texture_size.y)
	# The sprites face up: rotated a quarter turn, they face the heading
	draw_set_transform(silhouette_center, heading.angle() + PI / 2, Vector2.ONE * fit)
	draw_texture(texture, -texture_size / 2, Color(SILHOUETTE_COLOR, alpha))
	draw_set_transform(Vector2.ZERO)

func _distance_to_rect(point: Vector2, rect: Rect2) -> float:
	return (point.clamp(rect.position, rect.end) - point).length()
