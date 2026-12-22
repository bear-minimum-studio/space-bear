extends WarningIndicator

## Warns about enemies outside of the screen, with the silhouette of the closest one behind the arrow,
## coming at the pilot, or a small pile of silhouettes when there are more of them

## Brightens the sprite, which is dark once tiny
const SILHOUETTE_COLOR = Color(1.8, 1.0, 1.1)
## Size of the silhouette, its longest side, in screen pixels
const SILHOUETTE_SIZE = 8.0

func _threats() -> Array:
	return get_tree().get_nodes_in_group(Groups.ENEMY)

## The enemy's own sprite, small and tinted, heading for the center of the screen
func _draw_threat(enemy: Node2D, count: int, tip: Vector2, direction: Vector2, arrow_scale: float, alpha: float):
	var sprite = enemy.get_node_or_null("Ship") as Sprite2D
	if sprite == null or sprite.texture == null:
		return
	# The sprites face up: rotated a quarter turn, they face the heading
	_draw_icon(sprite.texture, _behind_arrow(tip, direction, arrow_scale, SILHOUETTE_SIZE, 2.0), SILHOUETTE_SIZE, alpha,
		count, (-direction).angle() + PI / 2, SILHOUETTE_COLOR)
