class_name UpgradeFact
extends HBoxContainer

## A number of UpgradeDetails, with its name. Hidden when the upgrade has none of it.

## After the number
@export var unit = ""

@onready var value: Label = $Value

func show_value(amount: float):
	visible = amount > 0.0
	value.text = UpgradeStats.write(amount) + unit
