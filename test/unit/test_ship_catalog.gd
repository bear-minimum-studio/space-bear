extends TestCase

## Every element of the upgrade tree, depth first
func _all_elements(elements: Array[ShipCatalogResourceElement] = ShipCatalog.catalog.ships) -> Array[ShipCatalogResourceElement]:
	var all: Array[ShipCatalogResourceElement] = []
	for element in elements:
		all.append(element)
		all.append_array(_all_elements(element.upgrades))
	return all

func test_every_upgrade_has_a_scene_a_name_and_a_price():
	for element in _all_elements():
		assert_not_null(element.scene, element.display_name)
		assert_ne(element.display_name, "default name", "upgrade without a name")
		assert_true(element.price > 0, "%s is free" % element.display_name)

func test_every_ship_model_appears_once_in_the_tree():
	var seen = {}
	for element in _all_elements():
		assert_false(seen.has(element.ship_model), "%s appears twice" % element.display_name)
		seen[element.ship_model] = true

## Otherwise an upgraded ship is not found in the tree, and the wheel offers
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
	var ship = load("res://npc/civilians/CivilianShip.tscn").instantiate()
	assert_null(ShipCatalog.find_ship_in_tree(ship))
	ship.free()

func test_select_next_ship_loops_back_to_the_first():
	var catalog: ShipCatalogResource = ShipCatalog.catalog.duplicate()
	catalog.current_selection = 0
	for i in catalog.size():
		catalog.select_next_ship()
	assert_eq(catalog.current_selection, 0)
