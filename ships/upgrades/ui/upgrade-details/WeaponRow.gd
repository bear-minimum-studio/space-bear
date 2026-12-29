class_name WeaponRow
extends HBoxContainer

## The turrets of a kind in UpgradeDetails: what they shoot, how many there are, and what they do.

@export var damage_icon: Texture2D
@export var repair_icon: Texture2D

@onready var turrets: UpgradeStat = $Turrets
@onready var power: UpgradeStat = $Power
@onready var on_shields: UpgradeStat = $OnShields
@onready var rate: UpgradeStat = $Rate
@onready var turret_range: UpgradeStat = $Range

func show_weapon(weapon: UpgradeStats.Weapon):
	turrets.icon = weapon.icon
	turrets.icon_color = &"heal" if weapon.healing else &"turret"
	turrets.show_value(weapon.count)
	power.icon = repair_icon if weapon.healing else damage_icon
	power.show_value(weapon.power)
	on_shields.show_value(weapon.power_on_shields if weapon.power_on_shields != weapon.power else 0)
	rate.show_value(weapon.shots_per_second)
	turret_range.show_value(weapon.turret_range)
