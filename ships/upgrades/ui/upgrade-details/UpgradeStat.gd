@tool
class_name UpgradeStat
extends HBoxContainer

## A number of UpgradeDetails, next to the icon that says what it is. Hidden when the upgrade has none of it.

@export var icon: Texture2D:
	set(new_icon):
		icon = new_icon
		_update_icon()
## In the palette
@export var icon_color: StringName = &"light_pink":
	set(new_color):
		icon_color = new_color
		_update_icon()
## Before and after the number
@export var prefix = ""
@export var unit = ""

@onready var icon_rect: TextureRect = $Icon
@onready var value: Label = $Value

func _ready():
	_update_icon()

func _update_icon():
	if icon_rect != null:
		icon_rect.texture = icon
		icon_rect.modulate = Palette.color(icon_color)

func show_value(amount: float):
	visible = amount > 0.0
	value.text = prefix + UpgradeStats.write(amount) + unit
