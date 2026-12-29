class_name UpgradeOption
extends Button

## A line of the upgrade menu: what the ship can become, and its price.
## What it does and its numbers are in UpgradeDetails.
## Pressed (toggled) while it is the selected one.

var upgrade: ShipCatalogResourceElement
var affordable = true

@onready var icon_place: Control = $Content/Icon
## For the upgrades with nothing to draw
@onready var default_icon: TextureRect = $Content/Icon/Default
@onready var name_label: Label = $Content/Name
@onready var price: Control = $Content/Price
@onready var content: Control = $Content
@onready var animation_player: AnimationPlayer = $AnimationPlayer

## How see-through the line gets without the ore for it
@export_range(0.0, 1.0, 0.05) var unaffordable_opacity = 0.55
## How much a shield alone lights up: that small, it would hardly be seen
@export_range(0.0, 1.0, 0.05) var shield_icon_glow = 0.6

func setup(new_upgrade: ShipCatalogResourceElement, is_affordable: bool):
	upgrade = new_upgrade
	affordable = is_affordable
	name_label.text = upgrade.display_name
	price.amount = upgrade.price
	if not affordable:
		price.label.add_theme_color_override(&"font_color", Palette.feedback(&"bad"))
	content.modulate.a = 1.0 if affordable else unaffordable_opacity
	if upgrade.icon != null:
		default_icon.texture = upgrade.icon
	else:
		_draw_icon(ShipLook.of_scene(upgrade.scene))

## The new ship, or the part to mount on it, nose up and as large as the place for it
func _draw_icon(look: ShipLook):
	default_icon.visible = look.is_empty()
	if look.is_empty():
		look.free()
		return
	var room = look.bounds()
	var center = room.get_center()
	if look.has_new_hull():
		# On the axis of the hull: a turret can stick out on one side
		center.y = 0.0
	var place = icon_place.custom_minimum_size
	look.rotation = -PI / 2
	look.scale = Vector2.ONE * minf(place.x, place.y) / maxf(room.size.x, room.size.y)
	look.position = place / 2 - look.transform.basis_xform(center)
	icon_place.add_child(look)
	if look.has_new_hull():
		# Around the ship, it would cover the whole line
		for shield in look.shields:
			shield.hide()
	else:
		for shield in look.shields:
			shield.material.set_shader_parameter(&"hit_intensity", shield_icon_glow)

## Not enough ore
func refuse():
	Helpers.restart_animation(animation_player, &"refused")
