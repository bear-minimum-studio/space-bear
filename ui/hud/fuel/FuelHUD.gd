extends HBoxContainer

## The fuel of the fleet, next to what the next jump takes: red when it is short.
## Hidden while the next jump is free.

@onready var label: Label = $Label

## What the next jump takes, at least
var needed = 0:
	set(value):
		needed = value
		_update()

func _ready():
	FlockResources.fuel_change.connect(_update)
	_update()

func _update():
	visible = needed > 0
	label.text = "%d/%d" % [FlockResources.fuel, needed]
	label.self_modulate = Palette.color(&"turret") if FlockResources.fuel < needed else Color.WHITE
