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

func _models(elements: Array) -> Array:
	return elements.map(func(e): return e.ship_model)

func _modules() -> Array:
	return mother_ship.get_children().filter(func(node): return node is MotherShipModule)

func test_every_module_is_well_defined():
	var elements = []
	for branch in ShipCatalog.catalog.mother_ship_upgrades:
		var level = branch
		while level != null:
			elements.append(level)
			level = null if level.upgrades.is_empty() else level.upgrades[0]
	assert_eq(_models(elements),
		[M.RAMPART, M.RAMPART_2, M.RAMPART_3, M.ARTILLERY, M.ARTILLERY_2, M.ARTILLERY_3])
	for element in elements:
		assert_true(element.price > 0, element.display_name)
		assert_ne(element.description, "", element.display_name)
		var module = element.scene.instantiate()
		assert_true(module is MotherShipModule, element.display_name)
		module.free()

func test_the_mothership_stays_with_its_damage():
	_hull().on_hit(200)
	await _upgrade_to(M.RAMPART)
	assert_true(is_instance_valid(mother_ship) and not mother_ship.is_queued_for_deletion())
	assert_eq(fleet.get_children(), [mother_ship])
	assert_eq(_hull().health, 300)

func test_the_branches_go_up_side_by_side():
	assert_eq(_models(ShipCatalog.upgrades_of(mother_ship)), [M.RAMPART, M.ARTILLERY])
	await _upgrade_to(M.ARTILLERY)
	assert_eq(_models(ShipCatalog.upgrades_of(mother_ship)), [M.RAMPART, M.ARTILLERY_2])
	await _upgrade_to(M.RAMPART)
	assert_eq(_models(ShipCatalog.upgrades_of(mother_ship)), [M.RAMPART_2, M.ARTILLERY_2])
	await _upgrade_to(M.ARTILLERY_2)
	assert_eq(_modules().size(), 2, "one module per branch: the second level replaces the first one")
	assert_eq(_shield().max_health, _strength(M.RAMPART), "the shield stays")
	await _upgrade_to(M.ARTILLERY_3)
	assert_eq(_models(ShipCatalog.upgrades_of(mother_ship)), [M.RAMPART_2], "nothing left for the guns")
	await _upgrade_to(M.RAMPART_2)
	await _upgrade_to(M.RAMPART_3)
	assert_false(ShipCatalog.is_upgradable(mother_ship))
	assert_eq(_modules().size(), 2)

## The health of the shield that a module gives
func _strength(model: int) -> int:
	for entry in ShipBench.all_upgrades():
		if entry[0].ship_model == model:
			var module: MotherShipModule = entry[0].scene.instantiate()
			var strength = module.shield_max_health
			module.free()
			return strength
	return 0

func test_the_rampart_strengthens_the_shield_and_the_hud_knows():
	var shown = []
	var listener = func(health, max_health, _difference): shown.assign([health, max_health])
	Events.mothership_shield_hp_changed.connect(listener)
	await _upgrade_to(M.RAMPART)
	assert_eq(shown, [_strength(M.RAMPART), _strength(M.RAMPART)], "a full shield stays full")
	_shield().health_system.on_hit(100)
	await _upgrade_to(M.RAMPART_2)
	assert_eq(shown, [_strength(M.RAMPART_2), _strength(M.RAMPART_2)], "a damaged one is filled up")
	Events.mothership_shield_hp_changed.disconnect(listener)
	# Up to the first rows of the fleet
	assert_true(_shield().shield_size > load("res://world/formation/FleetFormation.tres").start_distance * 1.5)

func test_the_guns_shoot_for_the_mothership():
	await _upgrade_to(M.ARTILLERY)
	for turret in _modules()[0].turrets.get_children():
		assert_eq(turret.shooter, mother_ship)
		assert_eq(turret.turret_allegiance, AbstractTurret.Allegiance.ALLY)
		assert_true(turret.turret_range > mother_ship.get_node("Turrets/Turret").turret_range)

## The fleet moves from one sector to the next
func test_the_modules_follow_in_the_next_sector():
	await _upgrade_to(M.RAMPART)
	fleet.remove_child(mother_ship)
	fleet.add_child(mother_ship)
	assert_eq(_models(ShipCatalog.upgrades_of(mother_ship)), [M.RAMPART_2, M.ARTILLERY])
	assert_eq(_modules().size(), 1)

## The upgrade menu shows what each level adds, whatever the other branch is at
func test_the_menu_previews_every_level():
	var added = {
		M.RAMPART: [1, 0], M.RAMPART_2: [1, 0], M.RAMPART_3: [1, 0],
		M.ARTILLERY: [0, 2], M.ARTILLERY_2: [0, 2], M.ARTILLERY_3: [0, 2],
	}
	for model in [M.RAMPART, M.ARTILLERY, M.ARTILLERY_2, M.RAMPART_2, M.RAMPART_3, M.ARTILLERY_3]:
		var element = Helpers.find_in_array(ShipCatalog.upgrades_of(mother_ship), func(e): return e.ship_model == model)
		var look = ShipLook.of_upgrade(mother_ship, element)
		assert_eq([look.shields.size(), look.turrets.size()], added[model], element.display_name)
		assert_false(look.has_new_hull(), element.display_name)
		look.free()
		await _upgrade_to(model)

func test_an_upgrade_with_nothing_to_draw_shows_the_hammer():
	var preview: UpgradePreview = load("res://ships/upgrades/ui/upgrade-preview/UpgradePreview.tscn").instantiate()
	preview.ship = mother_ship
	mother_ship.add_child(preview)
	var nothing = ShipCatalogResourceElement.new()
	nothing.scene = PackedScene.new()
	var module = MotherShipModule.new()
	nothing.scene.pack(module)
	module.free()
	preview.show_upgrade(nothing)
	assert_true(preview.default_icon.visible)
	preview.show_upgrade(ShipCatalog.upgrades_of(mother_ship)[0])
	assert_false(preview.default_icon.visible)
	preview.remove()

## The drawing is not in the middle of its image: the offset of the sprite makes up for it, so that the camera,
## the shield and the turrets are centered on the hull
func test_the_hull_is_centered_on_the_ship():
	var hull: Sprite2D = mother_ship.ship
	var used = hull.texture.get_image().get_used_rect()
	var center = Vector2(used.position) + used.size / 2.0 - hull.texture.get_size() / 2.0 + hull.offset
	assert_true(center.length() <= 1.0, "off by %s" % center)
	assert_eq(mother_ship.flammes.offset, hull.offset, "the flames follow")
