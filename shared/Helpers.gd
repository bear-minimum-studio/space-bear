class_name Helpers

extends Node2D

# Second argument is array of nodes. Can't type it properly though,
# because sometimes it is Node2D and sometimes Node
static func find_nearest_node(reference: Node2D, other_nodes: Array):
	var nearest = null
	var distance = null
	for current_node in other_nodes:
		var current_distance = reference.global_position.distance_to(current_node.global_position)
		if distance == null:
			nearest = current_node
			distance = current_distance
		elif current_distance < distance:
			nearest = current_node
			distance = current_distance

	return nearest

static func get_velocity(node: PhysicsBody2D) -> Vector2:
	if node is RigidBody2D:
		return node.linear_velocity
	elif node is CharacterBody2D:
		return node.velocity
	elif node is StaticBody2D:
		return node.constant_linear_velocity
	else:
		return Vector2.ZERO

static func angle_to_trigonometry_range(angle: float):
	return fposmod(angle - PI, 2 * PI) - PI

static func find_in_array(arr: Array, find_method: Callable):
	for elem in arr:
		if find_method.call(elem) == true:
			return elem
	return null

## The part of the world on screen, without that proportion of it along its edges
static func screen_in_world(node: CanvasItem, margin := Vector2.ZERO) -> Rect2:
	var screen = node.get_viewport().get_canvas_transform().affine_inverse() * node.get_viewport_rect()
	var cut = screen.size * margin
	return screen.grow_individual(-cut.x, -cut.y, -cut.x, -cut.y)

## Plays the animation from its start, whatever was playing. Its first keys apply right away:
## play() alone waits for the next frame, and would let one be drawn with what the last animation left.
static func restart_animation(player: AnimationPlayer, animation: StringName, speed := 1.0):
	player.stop()
	player.play(animation, -1, speed)
	player.advance(0)
