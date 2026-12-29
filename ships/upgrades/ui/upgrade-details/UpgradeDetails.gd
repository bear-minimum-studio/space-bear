class_name UpgradeDetails
extends PanelContainer

## Under the ship in the upgrade menu, what the selected upgrade does: a few words, and its numbers as icons.
## A line for each kind of turret it has, and one for its shield. Only what the upgrade has is shown.

@export var weapon_row_scene: PackedScene

@onready var description: Label = $Lines/Top/Description
@onready var hull: UpgradeStat = $Lines/Top/Hull
## A row for each kind of turret
@onready var weapons: Container = $Lines/Weapons
@onready var shield_row: Container = $Lines/Shield
@onready var shield: UpgradeStat = $Lines/Shield/Health
@onready var shield_radius: UpgradeStat = $Lines/Shield/Radius
@onready var shield_recharge: UpgradeStat = $Lines/Shield/Recharge

func show_upgrade(upgrade: ShipCatalogResourceElement):
	var stats = UpgradeStats.of_scene(upgrade.scene)
	description.text = upgrade.description
	hull.show_value(stats.hull)
	for row in weapons.get_children():
		weapons.remove_child(row)
		row.queue_free()
	for weapon in stats.weapons:
		var row: WeaponRow = weapon_row_scene.instantiate()
		weapons.add_child(row)
		row.show_weapon(weapon)
	weapons.visible = not stats.weapons.is_empty()
	shield_row.visible = stats.shield > 0
	shield.show_value(stats.shield)
	shield_radius.show_value(stats.shield_radius)
	shield_recharge.show_value(stats.shield_recharge_delay)
