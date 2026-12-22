extends WarningIndicator

## Warns about drifting asteroids coming from outside of the screen, with a small asteroid behind the arrow

@export var rock_texture: Texture2D = preload("res://world/asteroids/asteroide1.png")
## Size of the rock, in screen pixels
const ROCK_SIZE = 9.0

func _threats() -> Array:
	return get_tree().get_nodes_in_group(Groups.DRIFTING_ASTEROIDS)

## Only the ones coming toward the screen
func _is_threatening(asteroid: Node2D, screen_in_world: Rect2) -> bool:
	return asteroid.linear_velocity.dot(screen_in_world.get_center() - asteroid.global_position) > 0.0

func _draw_threat(_closest: Node2D, _count: int, tip: Vector2, direction: Vector2, arrow_scale: float, alpha: float):
	_draw_icon(rock_texture, _behind_arrow(tip, direction, arrow_scale, ROCK_SIZE), ROCK_SIZE, alpha)
