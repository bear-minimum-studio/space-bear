@tool
extends Sprite2D

## Soft halo drawn behind a ship so it stands out from the background.
## The color (and its alpha, for the strength) is set with modulate.

const TEXTURE_SIZE = 64.0

## When set, the halo size follows this sprite, also in the editor
@export var fit_to: Sprite2D:
	set(value):
		fit_to = value
		_update_size()
## Halo radius relative to the size of fit_to
@export_range(0.0, 2.0, 0.05) var fit_ratio = 0.7:
	set(value):
		fit_ratio = value
		_update_size()
## Halo radius in pixels, used when fit_to is not set
@export_range(4.0, 200.0, 1.0) var radius = 32.0:
	set(value):
		radius = value
		_update_size()

func _ready():
	_update_size()

func _process(_delta):
	# Follow the sprite while editing (texture or scale changes)
	if Engine.is_editor_hint():
		_update_size()

func _update_size():
	var halo_radius = radius
	if fit_to != null and fit_to.texture != null:
		var sprite_size = fit_to.texture.get_size() * fit_to.scale
		halo_radius = max(sprite_size.x, sprite_size.y) * fit_ratio
	scale = Vector2.ONE * halo_radius * 2.0 / TEXTURE_SIZE
