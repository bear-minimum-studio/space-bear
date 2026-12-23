extends MarginContainer

const GAIN_COLOR = Color(1.0, 0.85, 0.3)
const SPEND_COLOR = Color(1.0, 0.4, 0.5)
const POP_SCALE = 1.4
const POP_DURATION = 0.4

@onready var resources_count = $ResourcesCount
@onready var amount_label = $ResourcesCount/Label

## What was just earned, above the counter. Gains close together add up.
@onready var gain_label = $ResourcesCount/Gain/Label
@onready var animation_player = $AnimationPlayer

var _displayed_amount: int
var _recent_gain = 0
var _pop_tween: Tween

func _ready():
	FlockResources.resources_change.connect(_on_resources_change)
	_displayed_amount = FlockResources.get_resources()
	resources_count.amount = _displayed_amount

func _on_resources_change():
	var new_amount = FlockResources.get_resources()
	var difference = new_amount - _displayed_amount
	_displayed_amount = new_amount
	resources_count.amount = new_amount

	if difference > 0:
		_pop(GAIN_COLOR, POP_SCALE)
		_show_gain(difference)
	elif difference < 0:
		_pop(SPEND_COLOR, 1.0 / POP_SCALE)

func _show_gain(amount: int):
	if not animation_player.is_playing():
		_recent_gain = 0
	_recent_gain += amount
	gain_label.text = "+%d" % _recent_gain
	animation_player.stop()
	animation_player.play(&"gain")

## Briefly scale and tint the counter, then bring it back to normal
func _pop(color: Color, target_scale: float):
	if _pop_tween:
		_pop_tween.kill()
	resources_count.pivot_offset = resources_count.size / 2
	resources_count.scale = Vector2.ONE * target_scale
	amount_label.modulate = color
	_pop_tween = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop_tween.tween_property(resources_count, "scale", Vector2.ONE, POP_DURATION)
	_pop_tween.tween_property(amount_label, "modulate", Color.WHITE, POP_DURATION * 2)
