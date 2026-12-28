extends MarginContainer

## The civilians in the fleet, without any total: more of them can be rescued along the way.
## What just changed shows above the counter.

@onready var amount: Label = $HBoxContainer/Amount
@onready var recent_change: RecentChange = $HBoxContainer/RecentChange

## -1 until the first count, which is not a change
var _displayed = -1

func update_count(nb_of_civilians: int):
	var difference = nb_of_civilians - _displayed
	if _displayed >= 0 and difference != 0:
		recent_change.add(difference, Palette.feedback(&"good" if difference > 0 else &"bad"))
	_displayed = nb_of_civilians
	amount.text = "%d" % nb_of_civilians
