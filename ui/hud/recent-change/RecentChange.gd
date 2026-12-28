extends Control
class_name RecentChange

## What a counter of the HUD just won or lost, above it for a moment. Changes of the same kind close together add up.
## Its "change" animation shows it, then fades it out.

@onready var label: Label = $Label
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _total = 0

func add(difference: int, color := Color.WHITE):
	if not animation_player.is_playing() or signi(difference) != signi(_total):
		_total = 0
	_total += difference
	label.text = "%+d" % _total
	label.self_modulate = color
	Helpers.restart_animation(animation_player, &"change")
