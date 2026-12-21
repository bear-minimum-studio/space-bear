@tool
extends ParallaxBackground

## The starry background. Each sector has its own mood: its tint, and scroll_base_offset,
## which moves the nebulae and the planets elsewhere.

## Multiplies the colors of the whole background, and of nothing else
@export var tint := Color.WHITE:
	set(value):
		tint = value
		_apply_tint()

func _ready():
	_apply_tint()

func _apply_tint():
	if is_node_ready():
		$Tint.color = tint
