@tool
extends Sprite2D
class_name FlipbookSprite

## A sprite that cycles through its frames, for flames and the like.
## Stands in for AnimatedTexture: with the Compatibility renderer (web exports),
## freeing an AnimatedTexture breaks its frame textures, which then draw as white squares
## everywhere else they are used (the prologue flames broke the mothership's).

@export var frames: Array[Texture2D] = []:
	set(value):
		frames = value
		_show_frame(0)
@export_range(0.1, 60.0, 0.1) var fps = 6.0

var _time = 0.0

func _ready():
	_show_frame(0)

func _process(delta):
	if frames.is_empty() or not is_visible_in_tree():
		return
	_time += delta
	_show_frame(floori(_time * fps))

func _show_frame(index: int):
	if frames.is_empty():
		return
	var frame = frames[index % frames.size()]
	if texture != frame:
		texture = frame
