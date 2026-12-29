class_name UpgradeDetails
extends PanelContainer

## Under the ship in the upgrade menu, what the selected upgrade does, in words and in numbers: a line for each
## kind of turret it has, then its hull and its shield. Only what the upgrade has is shown.

@export var weapon_row_scene: PackedScene

@onready var description: Label = $Lines/Top/Description
@onready var not_enough: Label = $Lines/Top/NotEnough
## The titles of the columns, and under them a row for each kind of turret
@onready var weapons: Container = $Lines/Weapons
@onready var header: WeaponRow = $Lines/Weapons/Header
@onready var weapon_rows: Container = $Lines/Weapons/Rows
@onready var hull: UpgradeFact = $Lines/Facts/Hull
@onready var on_shields: UpgradeFact = $Lines/Facts/OnShields
@onready var shield: UpgradeFact = $Lines/Facts/Shield
@onready var shield_radius: UpgradeFact = $Lines/Facts/ShieldRadius
@onready var shield_recharge: UpgradeFact = $Lines/Facts/ShieldRecharge

func show_upgrade(upgrade: ShipCatalogResourceElement, affordable: bool):
	description.text = upgrade.description
	not_enough.visible = not affordable
	var stats = UpgradeStats.of_scene(upgrade.scene)
	_show_weapons(stats.weapons)
	hull.show_value(stats.hull)
	shield.show_value(stats.shield)
	shield_radius.show_value(stats.shield_radius)
	shield_recharge.show_value(stats.shield_recharge_delay)

func _show_weapons(all: Array[UpgradeStats.Weapon]):
	for row in weapon_rows.get_children():
		weapon_rows.remove_child(row)
		row.queue_free()
	weapons.visible = not all.is_empty()
	var power_on_shields = 0
	for weapon in all:
		var row: WeaponRow = weapon_row_scene.instantiate()
		weapon_rows.add_child(row)
		row.show_weapon(weapon)
		if weapon.power_on_shields != weapon.power:
			power_on_shields = weapon.power_on_shields
	on_shields.show_value(power_on_shields)
	if weapons.visible:
		header.power.text = "Repair" if all.all(func(weapon): return weapon.healing) else "Damage"
