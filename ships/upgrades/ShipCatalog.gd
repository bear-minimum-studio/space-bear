extends Node

var catalog = load("res://ships/upgrades/ShipCatalog.tres")

enum ShipModels {
	CIVILIAN,
	SMALL_TURRET,
	SMALL_SHIELD,
	SMALL_HEAL,
	SHIELD,
	HEAL,
	DOUBLE_TURRET,
	LASER_TURRET,
	SUPER_BULLET_TURRET,
	TRANSPORT,
	CRUISER,
	SHIELD_2,
	HEAL_2,
	CRUISER_2,
	MOTHER_SHIP,
	RAMPART,
	RAMPART_2,
	ARTILLERY,
	ARTILLERY_2,
	RAMPART_3,
	ARTILLERY_3,
	SMALL_SHIELD_2,
	SMALL_HEAL_2,
	DOUBLE_TURRET_2,
	LASER_TURRET_2,
	SUPER_BULLET_TURRET_2,
	MISSILE,
	MISSILE_2,
}

func _find_ship_in_tree_recursive(ship: AbstractCivilianShip, upgrades_array: Array[ShipCatalogResourceElement]):
	if upgrades_array.size() == 0:
		return null

	for ship_catalog_element in upgrades_array:
		if ship.ship_model == ship_catalog_element.ship_model:
			return ship_catalog_element
		
		var recursively_found_ship_or_null = _find_ship_in_tree_recursive(ship, ship_catalog_element.upgrades)
		if recursively_found_ship_or_null != null:
			return recursively_found_ship_or_null

	return null

func find_ship_in_tree(ship: AbstractCivilianShip):
	return _find_ship_in_tree_recursive(ship, catalog.ships + catalog.transport_upgrades)

## What the ship can become next: a plain civilian ship can become any of the first small ships,
## a transport any of the first big ones, the mothership can get the next level of each of its branches
func upgrades_of(ship: AbstractCivilianShip) -> Array[ShipCatalogResourceElement]:
	if ship.ship_model == ShipModels.TRANSPORT:
		return catalog.transport_upgrades
	if ship is MotherShip:
		return ship.next_upgrades()
	var in_catalog = find_ship_in_tree(ship)
	return catalog.ships if in_catalog == null else in_catalog.upgrades

## The ship can still become something else: not a fully upgraded ship
func is_upgradable(ship: Node) -> bool:
	return ship is AbstractCivilianShip and ship.can_be_upgraded() \
		and not upgrades_of(ship).is_empty()

## The fleet has enough ore for one of the ship's upgrades
func can_afford_an_upgrade(ship: Node) -> bool:
	if not ship is AbstractCivilianShip or not ship.can_be_upgraded():
		return false
	return upgrades_of(ship).any(func(upgrade): return upgrade.price <= FlockResources.get_resources())

## Some ship of the fleet can still be upgraded, whatever it costs
func fleet_has_an_upgradable_ship() -> bool:
	return get_tree().get_nodes_in_group(Groups.FLOCK).any(is_upgradable)

## An upgrade can still be made in this sector: a ship can be upgraded, and the fleet has
## the ore for it or can still get some (asteroids to mine, enemies to kill)
func upgrade_still_possible() -> bool:
	if not fleet_has_an_upgradable_ship():
		return false
	if fleet_can_afford_an_upgrade():
		return true
	return not get_tree().get_nodes_in_group(Groups.RESOURCES_DEPOSIT).is_empty() \
		or not get_tree().get_nodes_in_group(Groups.ENEMY).is_empty()

## Some ship of the fleet can still be upgraded with the ore the fleet has
func fleet_can_afford_an_upgrade() -> bool:
	return get_tree().get_nodes_in_group(Groups.FLOCK).any(can_afford_an_upgrade)
