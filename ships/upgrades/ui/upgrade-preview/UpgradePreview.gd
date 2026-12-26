class_name UpgradePreview
extends Node2D

## Shows in the game what an upgrade changes on a ship, see-through, over the ship itself.
## Lives on the ship while the upgrade menu is open. Its pulse is an animation of the scene.

## How much is left to see of the ship when the upgrade gives it another hull
@export_range(0.0, 1.0, 0.05) var replaced_ship_opacity = 0.2

var ship: AbstractCivilianShip

## For the upgrades with nothing to draw
@onready var default_icon: Sprite2D = $Default
@onready var _ship_opacity = ship.modulate.a
var _look: ShipLook

## Out of the ship's colors (top_level): the ship fades, not its preview
func _ready():
	global_transform = Transform2D(ship.global_rotation, ship.global_position)

func show_upgrade(upgrade: ShipCatalogResourceElement):
	_clear()
	_look = ShipLook.of_upgrade(ship, upgrade)
	_look.use_parent_material = true
	add_child(_look)
	default_icon.visible = _look.is_empty()
	if _look.has_new_hull():
		ship.modulate.a = _ship_opacity * replaced_ship_opacity

## Leaves the ship as it was
func remove():
	_clear()
	queue_free()

func _clear():
	ship.modulate.a = _ship_opacity
	if _look != null:
		_look.free()
		_look = null
