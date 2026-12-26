extends TestCase

## The mothership is upgraded in place: it leads the fleet, nobody must lose track of it

const M = ShipCatalog.ShipModels

var fleet: Node2D
var mother_ship: MotherShip

func before_each():
	fleet = Node2D.new()
	add_child(fleet)
	mother_ship = load("res://ships/mother-ship/MotherShip.tscn").instantiate()
	fleet.add_child(mother_ship)

func after_each():
	fleet.free()

func _upgrade_to(model: int):
	var element = Helpers.find_in_array(ShipCatalog.upgrades_of(mother_ship), func(e): return e.ship_model == model)
	assert_not_null(element, "%s is offered" % M.find_key(model))
	mother_ship.upgrade(element)
	await next_frame()

func _hull() -> HealthSystem:
	return mother_ship.get_node("HealthSystem")

func _shield() -> Shield:
	return mother_ship.get_node("Shield")

func test_every_module_is_well_defined():
	var elements = []
	for branch in ShipCatalog.catalog.mother_ship_upgrades:
		assert_eq(branch.upgrades.size(), 1, branch.display_name)
		elements += [branch] + branch.upgrades
	assert_eq(elements.map(func(e): return e.ship_model),
		[M.RAMPART, M.RAMPART_2, M.ARTILLERY, M.ARTILLERY_2, M.WORKSHOP, M.WORKSHOP_2])
	for element in elements:
		assert_true(element.price > 0, element.display_name)
		var module = element.scene.instantiate()
		assert_true(module is MotherShipModule, element.display_name)
		module.free()

func test_the_mothership_stays_with_its_damage():
	_hull().on_hit(200)
	await _upgrade_to(M.RAMPART)
	assert_true(is_instance_valid(mother_ship) and not mother_ship.is_queued_for_deletion())
	assert_eq(fleet.get_children(), [mother_ship])
	assert_eq(_hull().health, 300)

func test_the_first_module_closes_the_other_branches():
	assert_eq(ShipCatalog.upgrades_of(mother_ship).size(), 3)
	await _upgrade_to(M.ARTILLERY)
	assert_eq(ShipCatalog.upgrades_of(mother_ship).map(func(e): return e.ship_model), [M.ARTILLERY_2])
	await _upgrade_to(M.ARTILLERY_2)
	assert_false(ShipCatalog.is_upgradable(mother_ship))
	assert_eq(mother_ship.get_children().filter(func(node): return node is MotherShipModule), [mother_ship.module],
		"the second level replaces the first one")

func test_the_rampart_strengthens_the_shield_and_the_hud_knows():
	var shown = []
	var listener = func(health, max_health, _difference): shown.assign([health, max_health])
	Events.mothership_shield_hp_changed.connect(listener)
	await _upgrade_to(M.RAMPART)
	assert_eq(shown, [250, 250], "a full shield stays full")
	_shield().health_system.on_hit(100)
	await _upgrade_to(M.RAMPART_2)
	assert_eq(shown, [450, 450], "a damaged one is filled up")
	Events.mothership_shield_hp_changed.disconnect(listener)
	# Up to the first rows of the fleet
	assert_true(_shield().shield_size > load("res://world/formation/FleetFormation.tres").start_distance * 1.5)

func test_the_guns_shoot_for_the_mothership():
	await _upgrade_to(M.ARTILLERY)
	for turret in mother_ship.module.turrets.get_children():
		assert_eq(turret.shooter, mother_ship)
		assert_eq(turret.turret_allegiance, AbstractTurret.Allegiance.ALLY)
		assert_true(turret.turret_range > mother_ship.get_node("Turrets/Turret").turret_range)

func test_the_workshop_repairs_the_hull_out_of_the_fights():
	await _upgrade_to(M.WORKSHOP)
	var module = mother_ship.module
	_hull().on_hit(100)
	assert_almost_eq(module.repair_timer.time_left, module.repair_delay, 0.1, "a hit makes it wait")
	module.repair_timer.timeout.emit()
	assert_eq(_hull().health, 405)
	assert_almost_eq(module.repair_timer.time_left, 1.0, 0.1, "then it goes on every second")
	_shield().health_system.on_hit(1)
	assert_almost_eq(module.repair_timer.time_left, module.repair_delay, 0.1, "a hit on the shield counts too")

## The fleet moves from one sector to the next
func test_the_workshop_goes_on_in_the_next_sector():
	await _upgrade_to(M.WORKSHOP)
	_hull().on_hit(100)
	mother_ship.module.repair_timer.start(0.2)
	fleet.remove_child(mother_ship)
	fleet.add_child(mother_ship)
	await get_tree().create_timer(0.4).timeout
	assert_eq(_hull().health, 405)
	assert_eq(mother_ship.ship_model, M.WORKSHOP)

## The upgrade menu shows what each module changes, as the player goes through the branches
func test_the_menu_previews_every_level():
	for branch in ShipCatalog.catalog.mother_ship_upgrades:
		var look = ShipLook.of_upgrade(mother_ship, branch)
		match branch.ship_model:
			M.RAMPART: assert_eq([look.shields.size(), look.turrets.size()], [1, 0])
			M.ARTILLERY: assert_eq([look.shields.size(), look.turrets.size()], [0, 2])
			M.WORKSHOP: assert_true(look.is_empty(), "the hammer is shown instead")
		assert_false(look.has_new_hull(), branch.display_name)
		look.free()

func test_the_menu_previews_the_second_levels():
	for first in [M.RAMPART, M.ARTILLERY, M.WORKSHOP]:
		after_each()
		before_each()
		await _upgrade_to(first)
		var second = ShipCatalog.upgrades_of(mother_ship)[0]
		var look = ShipLook.of_upgrade(mother_ship, second)
		assert_false(look.is_empty(), second.display_name)
		look.free()

func test_an_upgrade_with_nothing_to_draw_shows_the_hammer():
	var preview: UpgradePreview = load("res://ships/upgrades/ui/upgrade-preview/UpgradePreview.tscn").instantiate()
	preview.ship = mother_ship
	mother_ship.add_child(preview)
	for branch in ShipCatalog.catalog.mother_ship_upgrades:
		preview.show_upgrade(branch)
		assert_eq(preview.default_icon.visible, branch.ship_model == M.WORKSHOP, branch.display_name)
	preview.remove()

## The drawing is not in the middle of its image: the offset of the sprite makes up for it, so that the camera,
## the shield and the turrets are centered on the hull
func test_the_hull_is_centered_on_the_ship():
	var hull: Sprite2D = mother_ship.ship
	var used = hull.texture.get_image().get_used_rect()
	var center = Vector2(used.position) + used.size / 2.0 - hull.texture.get_size() / 2.0 + hull.offset
	assert_true(center.length() <= 1.0, "off by %s" % center)
	assert_eq(mother_ship.flammes.offset, hull.offset, "the flames follow")
