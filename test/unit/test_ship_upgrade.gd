extends TestCase

## The fleet the ships live in during a test
var fleet: Node2D
var upgraded: Array = []

func before_each():
	FlockResources.reset()
	upgraded = []
	fleet = Node2D.new()
	add_child(fleet)
	Events.ship_upgraded.connect(_on_ship_upgraded)

func after_each():
	Events.ship_upgraded.disconnect(_on_ship_upgraded)
	fleet.free()
	FlockResources.reset()

func _on_ship_upgraded(ship):
	upgraded.append(ship)

func _spawn(scene_path: String) -> AbstractCivilianShip:
	var ship: AbstractCivilianShip = load(scene_path).instantiate()
	ship.position = Vector2(120, -40)
	ship.rotation = 0.7
	fleet.add_child(ship)
	return ship

func _first_upgrade(model: ShipCatalog.ShipModels) -> ShipCatalogResourceElement:
	return Helpers.find_in_array(ShipCatalog.catalog.ships, func(e): return e.ship_model == model)

func test_upgrade_replaces_the_ship_in_place():
	var ship = _spawn("res://ships/civilians/civilian-ship/CivilianShip.tscn")
	var behavior = ship.behavior
	ship.formation_rank = 3

	ship.upgrade(_first_upgrade(ShipCatalog.ShipModels.SMALL_TURRET))

	assert_eq(upgraded.size(), 1)
	var new_ship: AbstractCivilianShip = upgraded[0]
	# Checked before the ships move again
	assert_eq(new_ship.global_position, Vector2(120, -40))
	assert_almost_eq(new_ship.global_rotation, 0.7)
	await next_frame()
	assert_false(is_instance_valid(ship), "the old ship is gone")
	assert_eq(new_ship.get_parent(), fleet)
	assert_eq(new_ship.ship_model, ShipCatalog.ShipModels.SMALL_TURRET)
	assert_eq(new_ship.behavior, behavior, "the new ship keeps flying with the fleet")
	assert_eq(new_ship.formation_rank, 3,
		"the new ship keeps its place in the formation")

func test_upgrade_keeps_a_boosted_ship_boosted():
	var ship = _spawn("res://ships/civilians/civilian-ship/CivilianShip.tscn")
	ship.boost_speed(3.0)
	ship.upgrade(_first_upgrade(ShipCatalog.ShipModels.SMALL_TURRET))
	await next_frame()
	var new_ship: AbstractCivilianShip = upgraded[0]
	var cruise_speed = new_ship.get_meta(AbstractCivilianShip.CRUISE_SPEED_META)
	assert_almost_eq(new_ship.speed, cruise_speed * 3.0)
	new_ship.reset_speed()
	assert_almost_eq(new_ship.speed, cruise_speed)

func test_everyone_stays_aboard():
	var ship = _spawn("res://ships/civilians/transport-ship/TransportShip.tscn")
	ship.number_of_passengers = 7
	ship.upgrade(ShipCatalog.catalog.transport_upgrades[0])
	await next_frame()
	assert_eq(upgraded[0].number_of_passengers, 7)

## The menu uses the scene of the ship to find which upgrades come next
func test_an_upgraded_ship_is_offered_its_own_upgrades():
	var ship = _spawn("res://ships/civilians/civilian-ship/CivilianShip.tscn")
	var turret = _first_upgrade(ShipCatalog.ShipModels.SMALL_TURRET)
	ship.upgrade(turret)
	await next_frame()
	assert_eq(ShipCatalog.find_ship_in_tree(upgraded[0]).upgrades, turret.upgrades)

## Upgrading a ship replaces it: one being sucked into the wormhole would vanish
## in the middle of it, and the evacuation would wait for it forever
func test_a_ship_going_through_the_wormhole_cannot_be_upgraded():
	var ship = _spawn("res://ships/civilians/civilian-ship/CivilianShip.tscn")
	FlockResources.earn_resources(1000)
	assert_true(ShipCatalog.is_upgradable(ship))
	ship.take_out_of_play()
	assert_false(ship.can_be_upgraded())
	assert_false(ShipCatalog.is_upgradable(ship))
	assert_false(ShipCatalog.can_afford_an_upgrade(ship))
