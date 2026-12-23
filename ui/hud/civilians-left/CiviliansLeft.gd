extends MarginContainer

## The civilians in the fleet, without any total: more of them can be rescued along the way.
## What just changed shows above the counter.

const RESCUE_COLOR = Color(0.55, 1.0, 0.7)
const LOSS_COLOR = Color(1.0, 0.4, 0.5)

@onready var amount: Label = $HBoxContainer/Amount
@onready var change_label: Label = $HBoxContainer/Change/Label
## Its "change" animation shows the change, then fades it out
@onready var animation_player: AnimationPlayer = $AnimationPlayer

## -1 until the first count, which is not a change
var _displayed = -1
var _recent_change = 0

func update_count(nb_of_civilians: int):
	var difference = nb_of_civilians - _displayed
	if _displayed >= 0 and difference != 0:
		_show_change(difference)
	_displayed = nb_of_civilians
	amount.text = "%d" % nb_of_civilians

## Changes of the same kind close together add up
func _show_change(difference: int):
	if not animation_player.is_playing() or signi(difference) != signi(_recent_change):
		_recent_change = 0
	_recent_change += difference
	change_label.text = "%+d" % _recent_change
	change_label.self_modulate = RESCUE_COLOR if difference > 0 else LOSS_COLOR
	animation_player.stop()
	animation_player.play(&"change")
