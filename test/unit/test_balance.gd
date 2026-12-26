extends TestCase

## What each upgrade is worth, measured in a real little fight (see ShipBench). Nothing in it is left to luck.
## To see them all: godot --headless --fixed-fps 60 --path . res://test/balance/ShipBench.tscn
## The limits are wide: they are there to catch what is useless or far too strong, not to freeze the numbers.
## Whether a whole game is well balanced is up to test/balance/balance.py.

const M = ShipCatalog.ShipModels
const WAVE = ShipBench.WAVES["wave"]
const ASSAULT = ShipBench.WAVES["assault"]

var bench: ShipBench

func before_each():
	bench = ShipBench.new()
	add_child(bench)

func after_each():
	bench.free()
	FlockResources.reset()

func test_the_measures_do_not_depend_on_luck():
	var cub = ShipCatalog.catalog.ships[0]
	assert_almost_eq(await bench.firepower(cub), await bench.firepower(cub), 0.1)
	var teddy = Helpers.find_in_array(ShipCatalog.catalog.ships, func(e): return e.ship_model == M.SMALL_SHIELD)
	assert_almost_eq(await bench.damage_taken(teddy, WAVE), await bench.damage_taken(teddy, WAVE), 1.0)

## Damage per second for each ore spent
func test_no_gun_is_a_bargain_nor_a_waste():
	var firepower = {}
	for entry in ShipBench.all_upgrades():
		var element: ShipCatalogResourceElement = entry[0]
		if not ShipBench.is_armed(element):
			continue
		firepower[element] = await bench.firepower(element)
		var per_ore = firepower[element] / entry[1]
		assert_true(per_ore > 0.45 and per_ore < 1.15, "%s: %.2f damage/s per ore" % [element.display_name, per_ore])
	for element in firepower:
		for upgrade in element.upgrades:
			assert_true(firepower[upgrade] > firepower[element] * 1.3, "%s is hardly better" % upgrade.display_name)

## A shield or a healer helps, and each level more than the one before, but the enemies still have to be shot down
func test_protections_help_without_making_the_fleet_invulnerable():
	for first in ShipBench.all_upgrades().map(func(entry): return entry[0]):
		if ShipBench.is_armed(first) or not _is_first_level(first):
			continue
		# The hull is the same at every level: so is what it takes without its equipment
		var alone = [await bench.damage_taken(first, WAVE, false), await bench.damage_taken(first, ASSAULT, false)]
		var before = 0.0
		var element = first
		while element != null:
			var wave = 1.0 - await bench.damage_taken(element, WAVE) / alone[0]
			var assault = 1.0 - await bench.damage_taken(element, ASSAULT) / alone[1]
			assert_true(assault > 0.05, "%s: useless, it avoids %d%% of an assault" % [element.display_name, assault * 100])
			assert_true(assault < 0.65, "%s: too strong, it avoids %d%% of an assault" % [element.display_name, assault * 100])
			assert_true(wave + assault > before * 1.1,
				"%s is hardly better: %.2f instead of %.2f" % [element.display_name, wave + assault, before])
			before = wave + assault
			element = null if element.upgrades.is_empty() else element.upgrades[0]

func _is_first_level(element: ShipCatalogResourceElement) -> bool:
	return element in ShipCatalog.catalog.ships + ShipCatalog.catalog.transport_upgrades + ShipCatalog.catalog.mother_ship_upgrades
