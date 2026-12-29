class_name UpgradeStats
extends RefCounted

## The numbers of an upgrade, read in its scene, the one the game uses: a ship, or a module of the mothership.
## They follow the balance of the game on their own.

## Turrets that are all the same
class Weapon:
	var display_name: String
	var count = 1
	## Taken by each shot, or given back when healing
	var power: int
	var power_on_shields: int
	var healing: bool
	var shots_per_second: float
	var turret_range: float

	func _init(turret: AbstractTurret):
		display_name = turret.display_name
		power = turret.shot_power()
		power_on_shields = turret.shot_power_on_shields()
		healing = turret.is_healing()
		shots_per_second = turret.shots_per_second
		turret_range = turret.turret_range

	func is_same(other: Weapon) -> bool:
		return display_name == other.display_name and power == other.power \
			and power_on_shields == other.power_on_shields and healing == other.healing \
			and shots_per_second == other.shots_per_second and turret_range == other.turret_range

var weapons: Array[Weapon] = []
## 0 for a module: the mothership keeps its own hull
var hull = 0
## 0 without a shield, or for a module that leaves the one of the mothership as it is
var shield = 0
var shield_radius = 0.0
## Seconds without a hit before the shield recharges
var shield_recharge_delay = 0.0

## "5", but "0.5"
static func write(number: float) -> String:
	return String.num(number, 1).trim_suffix(".0")

static func of_scene(scene: PackedScene) -> UpgradeStats:
	var source = scene.instantiate()
	var stats = UpgradeStats.new()
	if source is AbstractShip:
		stats.hull = source.get_node("HealthSystem").max_health
	elif source is MotherShipModule and source.shield_max_health > 0:
		stats._set_shield(source.shield_max_health, source.shield_size, source.shield_recharge_delay)
	for child in source.get_children():
		if child is Shield:
			stats._set_shield(child.max_health, child.shield_size, child.recharge_delay_seconds)
	var turrets: Turrets = source.get_node_or_null("Turrets")
	if turrets != null:
		for turret in turrets.all():
			stats._add_weapon(Weapon.new(turret))
	source.free()
	return stats

func _set_shield(health: int, radius: float, recharge_delay: float):
	shield = health
	shield_radius = radius
	shield_recharge_delay = recharge_delay

func _add_weapon(weapon: Weapon):
	var same = Helpers.find_in_array(weapons, weapon.is_same)
	if same != null:
		same.count += 1
	else:
		weapons.append(weapon)
