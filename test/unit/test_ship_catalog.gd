extends TestCase

## Every element of the upgrade tree, depth first
func _all_elements(elements: Array[ShipCatalogResourceElement] = ShipCatalog.catalog.ships + ShipCatalog.catalog.transport_upgrades) -> Array[ShipCatalogResourceElement]:
	var all: Array[ShipCatalogResourceElement] = []
	for element in elements:
		all.append(element)
		all.append_array(_all_elements(element.upgrades))
	return all

func test_every_upgrade_has_a_scene_a_name_and_a_price():
	for element in _all_elements():
		assert_not_null(element.scene, element.display_name)
		assert_ne(element.display_name, "default name", "upgrade without a name")
		assert_ne(element.description, "", "%s does not say what it does" % element.display_name)
		assert_true(element.price > 0, "%s is free" % element.display_name)

func test_every_ship_model_appears_once_in_the_tree():
	var seen = {}
	for element in _all_elements():
		assert_false(seen.has(element.ship_model), "%s appears twice" % element.display_name)
		seen[element.ship_model] = true

## Otherwise an upgraded ship is not found in the tree, and the menu offers
## the first-level upgrades again
func test_every_upgrade_scene_has_the_ship_model_of_its_catalog_entry():
	for element in _all_elements():
		var ship = element.scene.instantiate()
		assert_true(ship is AbstractCivilianShip, "%s is not a civilian ship" % element.display_name)
		assert_eq(ship.ship_model, element.ship_model, element.display_name)
		ship.free()

func test_find_ship_in_tree_finds_nested_upgrades():
	for element in _all_elements():
		var ship = element.scene.instantiate()
		assert_eq(ShipCatalog.find_ship_in_tree(ship), element, element.display_name)
		ship.free()

func test_a_plain_civilian_ship_is_not_in_the_tree():
	var ship = load("res://ships/civilians/civilian-ship/CivilianShip.tscn").instantiate()
	assert_null(ShipCatalog.find_ship_in_tree(ship))
	ship.free()

## Selecting a ship is only for upgrading it
func test_only_ships_with_upgrades_left_are_upgradable():
	var upgradable = {
		"res://ships/civilians/civilian-ship/CivilianShip.tscn": true,
		"res://ships/civilians/transport-ship/TransportShip.tscn": true,
		"res://ships/mother-ship/MotherShip.tscn": true,
	}
	for path in upgradable:
		var ship = load(path).instantiate()
		assert_eq(ShipCatalog.is_upgradable(ship), upgradable[path], path)
		ship.free()
	for element in _all_elements():
		var ship = element.scene.instantiate()
		assert_eq(ShipCatalog.is_upgradable(ship), not element.upgrades.is_empty(), element.display_name)
		ship.free()

## The ships that shoot are at their second level once their weapon is chosen
func test_every_ship_can_be_improved_once_specialized():
	for element in ShipCatalog.catalog.ships + ShipCatalog.catalog.transport_upgrades:
		assert_false(element.upgrades.is_empty(), element.display_name)
	for turret_ship in ShipCatalog.catalog.ships[0].upgrades:
		assert_eq(turret_ship.upgrades.size(), 1, turret_ship.display_name)

## The hull stays the same: something else must tell the levels apart
func test_every_second_level_shows_on_the_ship():
	for element in _all_elements():
		for upgrade in element.upgrades:
			var ship = element.scene.instantiate()
			add_child(ship)
			var look = ShipLook.of_upgrade(ship, upgrade)
			assert_false(look.is_empty(), upgrade.display_name)
			look.free()
			ship.free()

func test_the_big_ships_come_from_the_transports_only():
	var civilian = load("res://ships/civilians/civilian-ship/CivilianShip.tscn").instantiate()
	var transport = load("res://ships/civilians/transport-ship/TransportShip.tscn").instantiate()
	assert_eq(ShipCatalog.upgrades_of(civilian), ShipCatalog.catalog.ships)
	assert_eq(ShipCatalog.upgrades_of(transport), ShipCatalog.catalog.transport_upgrades)
	for element in _all_elements():
		var ship = element.scene.instantiate()
		var is_big = element in _all_elements(ShipCatalog.catalog.transport_upgrades)
		assert_eq(ship.number_of_passengers, transport.number_of_passengers if is_big else civilian.number_of_passengers,
			"%s has everyone aboard" % element.display_name)
		var formation = load("res://world/formation/FleetFormation.tres")
		add_child(ship)
		if is_big:
			assert_eq(formation.cells_for(ship), Vector2i(2, 2), "%s takes the room of a transport" % element.display_name)
		else:
			assert_eq(formation.cells_for(ship), Vector2i.ONE, "%s stays small" % element.display_name)
		ship.free()
	civilian.free()
	transport.free()
