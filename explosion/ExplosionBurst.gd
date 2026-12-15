extends Node2D

## The bright part of an explosion: a flash of light and a shockwave ring,
## both gone in a fraction of a second. Sized for an explosion of scale 1.

const DURATION = 0.5
const FLASH_DURATION = 0.18
const FLASH_RADIUS = 60.0
const RING_START_RADIUS = 10.0
const RING_END_RADIUS = 55.0
const RING_START_WIDTH = 5.0
const FLASH_COLOR = Color(1.0, 0.85, 0.55)
const RING_COLOR = Color(1.0, 0.6, 0.3)

static var _flash_texture: GradientTexture2D

var flash_color = FLASH_COLOR
var ring_color = RING_COLOR
## Scales the flash and the ring, on top of the node's own scale
var size = 1.0

var _time = 0.0

func _ready():
	var additive = CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive
	if _flash_texture == null:
		_flash_texture = _make_flash_texture()

func _process(delta):
	_time += delta
	if _time >= DURATION:
		queue_free()
		return
	queue_redraw()

func _draw():
	var flash_progress = _time / FLASH_DURATION
	if flash_progress < 1.0:
		var radius = FLASH_RADIUS * size * (0.6 + 0.4 * ease(flash_progress, 0.3))
		draw_texture_rect(_flash_texture, Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(flash_color, 1.0 - flash_progress))

	var progress = _time / DURATION
	var ring_radius = lerpf(RING_START_RADIUS, RING_END_RADIUS, ease(progress, 0.25)) * size
	draw_arc(Vector2.ZERO, ring_radius, 0.0, TAU, 48, Color(ring_color, (1.0 - progress) * (1.0 - progress)), (RING_START_WIDTH * (1.0 - progress) + 1.0) * size, true)

static func _make_flash_texture() -> GradientTexture2D:
	var gradient = Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	gradient.add_point(0.35, Color(1, 1, 1, 0.7))
	var texture = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture
