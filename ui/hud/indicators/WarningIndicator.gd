extends EdgeIndicator
class_name WarningIndicator

## Base of the warnings about threats coming from outside of the screen: an arrow around the pilot
## toward them, with an icon behind it. Threats in the same direction share one warning.
## The closer they get, the bigger and the faster it blinks.
## Subclasses tell what the threats are, and draw the icon.

## Beyond that distance from the screen, in world units, threats are not worth a warning yet
@export var warning_range = 2000.0
## Size of the arrow once the threat reaches the edge of the screen
@export var max_proximity_scale = 1.6

const WARNING_BLINK_SPEED = 6.0

## What to warn about, on screen or not
func _threats() -> Array:
	return []

## Whether that threat is worth a warning, given the part of the world on screen
func _is_threatening(_threat: Node2D, _screen_in_world: Rect2) -> bool:
	return true

## The icon behind the arrow, for the closest threat in that direction out of `count`
func _draw_threat(_closest: Node2D, _count: int, _tip: Vector2, _direction: Vector2, _arrow_scale: float, _alpha: float):
	pass

func _draw():
	var center = _ring_center()
	var groups = _group_by_direction(center)
	for bucket in groups:
		var group = groups[bucket]
		var direction = _bucket_direction(bucket)
		var arrow_scale = lerpf(1.0, max_proximity_scale, group.closeness)
		var blink_speed = WARNING_BLINK_SPEED * (1.0 + group.closeness)
		var alpha = 0.7 + 0.3 * sin(_time * blink_speed)
		var tip = _ring_tip(center, direction)
		_draw_arrow(tip, direction, arrow_scale, alpha)
		_draw_threat(group.closest, group.count, tip, direction, arrow_scale, alpha)

## bucket index -> {closeness of the closest threat in that direction, from 0 to 1, that threat, count}
func _group_by_direction(center: Vector2) -> Dictionary:
	var screen = Rect2(Vector2.ZERO, size)
	var canvas_transform = get_viewport().get_canvas_transform()
	var screen_in_world = canvas_transform.affine_inverse() * screen
	var groups = {}
	for threat in _threats():
		if not threat is Node2D or threat.is_queued_for_deletion():
			continue
		var on_screen = canvas_transform * threat.global_position
		if screen.has_point(on_screen) or not _is_threatening(threat, screen_in_world):
			continue
		var distance = _distance_to_rect(threat.global_position, screen_in_world)
		if distance > warning_range:
			continue
		var bucket = _direction_bucket((on_screen - center).normalized())
		var group = groups.get_or_add(bucket, {"closeness": -1.0, "closest": null, "count": 0})
		var closeness = 1.0 - distance / warning_range
		if closeness > group.closeness:
			group.closeness = closeness
			group.closest = threat
		group.count += 1
	return groups
