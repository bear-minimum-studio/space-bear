extends MarginContainer

const GAIN_COLOR = Color(1.0, 0.85, 0.3)
const SPEND_COLOR = Color(1.0, 0.4, 0.5)
const POP_SCALE = 1.4
const POP_DURATION = 0.25
const APPEAR_DURATION = 0.4

@onready var resources_count = $ResourcesCount
@onready var amount_label = $ResourcesCount/Label

var _displayed_amount: int
var _pop_tween: Tween

func _ready():
	FlockResources.resources_change.connect(_on_resources_change)
	_displayed_amount = FlockResources.get_resources()
	resources_count.amount = _displayed_amount
	# Nothing to show until the fleet has ore: one less thing on screen at the start
	visible = _displayed_amount > 0

func _on_resources_change():
	var new_amount = FlockResources.get_resources()
	var difference = new_amount - _displayed_amount
	_displayed_amount = new_amount
	resources_count.amount = new_amount

	if not visible and new_amount > 0:
		visible = true
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, APPEAR_DURATION)
	if difference > 0:
		_pop(GAIN_COLOR, POP_SCALE)
	elif difference < 0:
		_pop(SPEND_COLOR, 1.0 / POP_SCALE)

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
