extends HBoxContainer
class_name FuelGauge

## Fuel units as a row of tanks: the first ones full, the others spent or missing

const ICON = preload("res://world/fuel/fuel_tank.svg")
const EMPTY_ALPHA = 0.3

## Size of a tank, in screen pixels
@export var icon_size = 12.0

func show_units(total: int, full: int):
	while get_child_count() < total:
		var icon = TextureRect.new()
		icon.texture = ICON
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2.ONE * icon_size
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
	for i in get_child_count():
		var icon = get_child(i)
		icon.visible = i < total
		icon.modulate = Palette.color(&"turret") if i < full else Palette.color(&"light_pink", EMPTY_ALPHA)
