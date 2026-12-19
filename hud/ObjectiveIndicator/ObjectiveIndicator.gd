extends "res://hud/AttackedShipsIndicator/AttackedShipsIndicator.gd"

## Points at what the pilot is looking for outside of the screen: an arrow around the pilot
## toward the stranded ships waiting to be brought back, with the fleet's icon behind it, the one of the HUD.
## Ships close to each other share one arrow, with a small pile of icons when there are several.
## And toward the rift once it is open, with its spiral behind it.
## Calmer than the warnings: faint, a slow pulse.

const STRANDED_COLOR = Color(0.55, 1.0, 0.85)
const RIFT_COLOR = Color(0.8, 0.45, 1.0)
## The same icon for every stranded ship, the fleet's in the HUD: it only tells that friends wait there, not which ship
const FRIEND_ICON = preload("res://hud/FleetProgression/vaisseau_ui.png")
const RIFT_ICON = preload("res://environment/wormhole/worm.png")
## Sizes of the icons, in screen pixels
const ICON_SIZE = 10.0
const RIFT_ICON_SIZE = 11.0
const RIFT_SPIN_SPEED = 1.2
## Stranded ships closer than that to each other, in world units, are one group, with one arrow
const CLUSTER_RADIUS = 500.0
## Groups whose arrows would be closer than that around the pilot, in radians, share one
const MERGE_ANGLE = deg_to_rad(18.0)
const PULSE_SPEED = 3.0

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)

func _process(delta):
	_time += delta
	queue_redraw()

func _draw():
	var screen = Rect2(Vector2.ZERO, size)
	var center = _ring_center()
	var canvas_transform = get_viewport().get_canvas_transform()
	var alpha = 0.55 + 0.1 * sin(_time * PULSE_SPEED)

	_draw_rift(screen, center, canvas_transform, alpha)

	var off_screen: Array[Vector2] = []
	for ship in get_tree().get_nodes_in_group(FleetRegroup.STRANDED_GROUP):
		if not ship is Node2D or ship.is_queued_for_deletion():
			continue
		if not screen.has_point(canvas_transform * ship.global_position):
			off_screen.append(ship.global_position)

	arrow_color = STRANDED_COLOR
	for group in _merge_by_direction(_cluster(off_screen), canvas_transform, center):
		var direction: Vector2 = group.direction
		var tip = _ring_tip(center, direction)
		_draw_arrow(tip, direction, 1.0, alpha)
		_draw_icon(FRIEND_ICON, tip - direction * (ARROW_LENGTH + ICON_SIZE / 2.0 + 1.0), ICON_SIZE, alpha, group.count)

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
	var tip = _ring_tip(center, direction)
	_draw_arrow(tip, direction, 1.0, alpha)
	_draw_icon(RIFT_ICON, tip - direction * (ARROW_LENGTH + RIFT_ICON_SIZE / 2.0 + 1.0), RIFT_ICON_SIZE, alpha, 1,
		_time * RIFT_SPIN_SPEED)
