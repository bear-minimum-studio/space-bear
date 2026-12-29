class_name WeaponRow
extends HBoxContainer

## A line of the turrets in UpgradeDetails: how many, which ones, and what they do. The titles of the columns are one too.

@onready var weapon_name: Label = $Name
@onready var power: Label = $Power
@onready var rate: Label = $Rate
@onready var turret_range: Label = $Range

func show_weapon(weapon: UpgradeStats.Weapon):
	weapon_name.text = "%d x %s" % [weapon.count, weapon.display_name]
	power.text = str(weapon.power)
	rate.text = "%s/s" % UpgradeStats.write(weapon.shots_per_second)
	turret_range.text = str(roundi(weapon.turret_range))
