extends Node2D

## Marks a drifting asteroid as a threat: a hot glow pulsing under it
## and a burning trail behind it, like a meteor

const GLOW_RADIUS = 75.0
const GLOW_COLOR = Color(1.0, 0.35, 0.15)
const GLOW_PULSE_SPEED = 5.0
const TRAIL_POINTS = 30
## Seconds between two points of the trail
const TRAIL_STEP = 0.08
const TRAIL_WIDTH = 60.0
const FADE_DURATION = 0.4

static var _glow_texture: GradientTexture2D

var _trail: Line2D
var _time = 0.0
var _step_time = 0.0

func _ready():
	z_index = -1
	var additive = CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive
	if _glow_texture == null:
		_glow_texture = _make_glow_texture()

	_trail = Line2D.new()
	_trail.top_level = true
	_trail.z_index = -2
	_trail.material = additive
	_trail.width = TRAIL_WIDTH
	_trail.width_curve = Curve.new()
	_trail.width_curve.add_point(Vector2(0.0, 0.0))
	_trail.width_curve.add_point(Vector2(1.0, 1.0))
	_trail.gradient = Gradient.new()
	_trail.gradient.set_color(0, Color(GLOW_COLOR, 0.0))
	_trail.gradient.set_color(1, Color(1.0, 0.6, 0.3, 0.7))
	_trail.joint_mode = Line2D.LINE_JOINT_ROUND
	add_child(_trail)

func _process(delta):
	_time += delta
	_step_time += delta
	if _step_time >= TRAIL_STEP:
		_step_time = 0.0
		_trail.add_point(global_position)
		if _trail.get_point_count() > TRAIL_POINTS:
			_trail.remove_point(0)
	# The newest point follows the asteroid smoothly
	if _trail.get_point_count() > 0:
		_trail.set_point_position(_trail.get_point_count() - 1, global_position)
	queue_redraw()

func _draw():
	var pulse = 0.75 + 0.25 * sin(_time * GLOW_PULSE_SPEED)
	var radius = GLOW_RADIUS * (0.9 + 0.1 * pulse)
	draw_texture_rect(_glow_texture, Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(GLOW_COLOR, pulse))

## No longer a threat: fades away
func extinguish():
	set_process(false)
	var tween = create_tween().set_parallel()
	tween.tween_property(self, "modulate:a", 0.0, FADE_DURATION)
	tween.tween_property(_trail, "modulate:a", 0.0, FADE_DURATION)
	tween.chain().tween_callback(queue_free)

static func _make_glow_texture() -> GradientTexture2D:
	var gradient = Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	return texture
