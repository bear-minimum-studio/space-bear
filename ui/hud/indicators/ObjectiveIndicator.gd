extends EdgeIndicator

## Points at what the pilot is looking for outside of the screen: an arrow around the pilot
## toward the stranded ships waiting to be brought back, with the fleet's icon behind it, the one of the HUD.
## Ships close to each other share one arrow, with a small pile of icons when there are several.
## And toward the rift once it is open, with its spiral behind it.
## And toward the fuel tanks to steal.
## Calmer than the warnings: faint, a slow pulse.

@export var rift_color = Color(0.8, 0.45, 1.0)
## The same icon for every stranded ship, the fleet's in the HUD: it only tells that friends wait there, not which ship
@export var friend_icon: Texture2D = preload("res://ui/hud/fleet-progression/vaisseau_ui.png")
@export var rift_icon: Texture2D = preload("res://world/wormhole/worm.png")
@export var fuel_icon: Texture2D = preload("res://world/fuel/fuel_tank.svg")
var fuel_color = Palette.color(&"turret")
## Sizes of the icons, in screen pixels
const ICON_SIZE = 10.0
const RIFT_ICON_SIZE = 11.0
const RIFT_SPIN_SPEED = 1.2
## Stranded ships closer than that to each other, in world units, are one group, with one arrow
const CLUSTER_RADIUS = 500.0
## Groups whose arrows would be closer than that around the pilot, in radians, share one
const MERGE_ANGLE = deg_to_rad(18.0)
const PULSE_SPEED = 3.0

func _draw():
	var screen = Rect2(Vector2.ZERO, size)
	var center = _ring_center()
	var canvas_transform = get_viewport().get_canvas_transform()
	var alpha = 0.55 + 0.1 * sin(_time * PULSE_SPEED)

	_draw_rift(screen, center, canvas_transform, alpha)

	_draw_targets(Groups.STRANDED, friend_icon, arrow_color, Color.WHITE, screen, center, canvas_transform, alpha)
	_draw_targets(Groups.FUEL, fuel_icon, fuel_color, fuel_color, screen, center, canvas_transform, alpha)

## An arrow and an icon toward the nodes of the group that are off screen
func _draw_targets(group_name: StringName, icon: Texture2D, color: Color, icon_color: Color, screen: Rect2,
		center: Vector2, canvas_transform: Transform2D, alpha: float):
	var off_screen: Array[Vector2] = []
	for node in get_tree().get_nodes_in_group(group_name):
		if not node is Node2D or node.is_queued_for_deletion():
			continue
		if not screen.has_point(canvas_transform * node.global_position):
			off_screen.append(node.global_position)

	for group in _merge_by_direction(_cluster(off_screen), canvas_transform, center):
		var direction: Vector2 = group.direction
		var tip = _ring_tip(center, direction)
		_draw_arrow(tip, direction, 1.0, alpha, color)
		_draw_icon(icon, _behind_arrow(tip, direction, 1.0, ICON_SIZE), ICON_SIZE, alpha, group.count, 0.0, icon_color)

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

func _draw_rift(screen: Rect2, center: Vector2, canvas_transform: Transform2D, alpha: float):
	var world = WorldReference.world_in_play()
	if world == null:
		return
	var wormhole: Node2D = world.wormhole
	if not wormhole.visible:
		return
	var on_screen = canvas_transform * wormhole.global_position
	if screen.has_point(on_screen):
		return
	var direction = (on_screen - center).normalized()
	var tip = _ring_tip(center, direction)
	_draw_arrow(tip, direction, 1.0, alpha, rift_color)
	_draw_icon(rift_icon, _behind_arrow(tip, direction, 1.0, RIFT_ICON_SIZE), RIFT_ICON_SIZE, alpha, 1,
		_time * RIFT_SPIN_SPEED, Color.WHITE, rift_color)
