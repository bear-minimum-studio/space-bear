extends Node2D

## The bright part of an explosion: a flash of light and a shockwave ring,
## both gone in a fraction of a second. Sized for an explosion of scale 1.
## The flash and its timing live in the scene: the "burst" animation plays once, then frees it.
## Only the ring is drawn here, its radius and fading keyed through ring_progress.

const RING_START_RADIUS = 10.0
const RING_END_RADIUS = 55.0
const RING_START_WIDTH = 5.0

@export var flash_color = Color(1.0, 0.85, 0.55):
	set(value):
		flash_color = value
		if is_node_ready():
			_apply_flash_color()
@export var ring_color = Color(1.0, 0.6, 0.3)
## Scales the flash and the ring, on top of the explosion's own scale
@export var size = 1.0:
	set(value):
		size = value
		scale = Vector2.ONE * size
## From 0 to 1 over the burst, keyed by the animation
@export var ring_progress = 0.0:
	set(value):
		ring_progress = value
		queue_redraw()

@onready var flash: Sprite2D = $Flash

func _ready():
	_apply_flash_color()

func _apply_flash_color():
	flash.modulate = Color(flash_color, flash.modulate.a)

func _draw():
	var fading = 1.0 - ring_progress
	var radius = lerpf(RING_START_RADIUS, RING_END_RADIUS, ease(ring_progress, 0.25))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(ring_color, fading * fading), RING_START_WIDTH * fading + 1.0, true)
