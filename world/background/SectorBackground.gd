@tool
extends ParallaxBackground
class_name SectorBackground

## The starry background. Each sector has its own mood: its tint, and its place in space,
## which moves the nebulae and the planets elsewhere.

## Multiplies the colors of the whole background, and of nothing else
@export var tint := Color.WHITE:
	set(value):
		tint = value
		_apply()
## As if the camera had already travelled that far, the other way: the far layers move less than the close ones.
## Not scroll_base_offset: it is divided by the camera's zoom, so the whole background
## would slide the wrong way each time the camera zooms, like on the arrival in a sector.
@export var place := Vector2.ZERO:
	set(value):
		place = value
		_apply()

func _ready():
	_apply()

func _apply():
	if not is_node_ready():
		return
	$Tint.color = tint
	for layer in get_children():
		if layer is ParallaxLayer:
			layer.motion_offset = place * layer.motion_scale
