extends Node2D
class_name SpeechBubble

## A short line said by a ship, written right above it rather than on the radio.
## It pops up, stays long enough to be read, then fades out.

const GROUP = "speech-bubbles"

## In world units: the camera is zoomed out, about 0.3
const FONT_SIZE = 34
const PADDING = Vector2(14, 8)
## Above the ship's center
const HEIGHT = 46.0
const TAIL_SIZE = 12.0
const BACKGROUND_COLOR = Color(0.156863, 0.0509804, 0.215686, 0.9)
const BORDER_COLOR = Color(0.95, 0.55, 0.85, 0.9)
const TEXT_COLOR = Color(1.0, 0.95, 0.98)
const POP_DURATION = 0.25
const HOLD_DURATION = 1.8
## Extra reading time per character
const HOLD_PER_CHARACTER = 0.04
const FADE_DURATION = 0.5

var text = ""
var _panel: PanelContainer

## The ship says the line. A line it was still saying goes away.
static func say(ship: Node2D, line: String) -> SpeechBubble:
	# The ship's UI never turns with it: the bubble stays upright
	var holder: Node = ship.get_node_or_null("UI")
	if holder == null:
		holder = ship
	var previous = holder.get_node_or_null("SpeechBubble")
	if previous != null:
		previous.free()
	var bubble = SpeechBubble.new()
	bubble.name = "SpeechBubble"
	bubble.text = line
	holder.add_child(bubble)
	return bubble

func _ready():
	add_to_group(GROUP)
	z_index = 10
	position = Vector2(0, -HEIGHT)

	_panel = PanelContainer.new()
	var style = StyleBoxFlat.new()
	style.bg_color = BACKGROUND_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = PADDING.x
	style.content_margin_right = PADDING.x
	style.content_margin_top = PADDING.y
	style.content_margin_bottom = PADDING.y
	_panel.add_theme_stylebox_override("panel", style)
	var label = Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	_panel.add_child(label)
	add_child(_panel)
	_panel.size = _panel.get_combined_minimum_size()
	# Its tail points at the ship, right under the bubble
	_panel.position = Vector2(-_panel.size.x / 2.0, -TAIL_SIZE - _panel.size.y + 2.0)

	scale = Vector2.ONE * 0.4
	var tween = create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, POP_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(HOLD_DURATION + HOLD_PER_CHARACTER * text.length())
	tween.tween_property(self, "modulate:a", 0.0, FADE_DURATION)
	tween.tween_callback(queue_free)

func _draw():
	var tail = PackedVector2Array([
		Vector2(-TAIL_SIZE * 0.7, -TAIL_SIZE - 1.0),
		Vector2(TAIL_SIZE * 0.7, -TAIL_SIZE - 1.0),
		Vector2(0, 0),
	])
	draw_colored_polygon(tail, BACKGROUND_COLOR)
	draw_line(tail[0], tail[2], BORDER_COLOR, 2.0, true)
	draw_line(tail[1], tail[2], BORDER_COLOR, 2.0, true)
