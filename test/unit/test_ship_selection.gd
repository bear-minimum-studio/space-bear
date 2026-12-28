extends TestCase

const TransportShipScene = preload("res://ships/civilians/transport-ship/TransportShip.tscn")
const TURRET_ICON = preload("res://weapons/turrets/tourelle_defense.png")
const HEALING_ICON = preload("res://weapons/turrets/tourelle_soin.png")

## The ships that have the colors of their role, with the weapon they carry
const SPECIALISTS = {
	"res://ships/civilians/small-shield-ship/SmallShieldShip.tscn": null,
	"res://ships/civilians/shield-ship/ShieldShip.tscn": null,
	"res://ships/civilians/small-healing-ship/SmallHealingShip.tscn": HEALING_ICON,
	"res://ships/civilians/healing-ship/HealingShip.tscn": HEALING_ICON,
	"res://ships/civilians/turret-ship/TurretShip.tscn": TURRET_ICON,
	"res://ships/civilians/double-turret-ship/DoubleTurretShip.tscn": TURRET_ICON,
	"res://ships/civilians/laser-ship/LaserShip.tscn": TURRET_ICON,
	"res://ships/civilians/super-bullet-ship/SuperBulletShip.tscn": TURRET_ICON,
	"res://ships/civilians/cruiser-ship/CruiserShip.tscn": TURRET_ICON,
	"res://ships/civilians/cruiser-ship/CruiserShip2.tscn": TURRET_ICON,
	"res://ships/civilians/shield-ship/ShieldShip2.tscn": null,
	"res://ships/civilians/healing-ship/HealingShip2.tscn": HEALING_ICON,
	"res://ships/civilians/small-shield-ship/SmallShieldShip2.tscn": null,
	"res://ships/civilians/small-healing-ship/SmallHealingShip2.tscn": HEALING_ICON,
	"res://ships/civilians/double-turret-ship/DoubleTurretShip2.tscn": TURRET_ICON,
	"res://ships/civilians/laser-ship/LaserShip2.tscn": TURRET_ICON,
	"res://ships/civilians/super-bullet-ship/SuperBulletShip2.tscn": TURRET_ICON,
	"res://ships/civilians/missile-ship/MissileShip.tscn": TURRET_ICON,
	"res://ships/civilians/missile-ship/MissileShip2.tscn": TURRET_ICON,
}

func _assert_contour_follows_selection(ship: AbstractCivilianShip, ship_name: String):
	for part in ["Ship", "Flammes"]:
		assert_true(ship.get_node(part).use_parent_material, ship_name + ": the contour shows on " + part)
	assert_null(ship.material, ship_name + ": no contour before the selection")
	ship.select()
	assert_eq(ship.material, ship.contour_material, ship_name + ": the contour shows")
	ship.unselect()
	assert_null(ship.material, ship_name + ": no contour after the selection")

func test_a_specialist_gets_the_contour_and_keeps_its_colors():
	for path in SPECIALISTS:
		var ship = load(path).instantiate()
		add_child(ship)
		_assert_contour_follows_selection(ship, path.get_file())
		# Its colors are those of its image: the hull has no material of its own
		assert_null(ship.get_node("Ship").material, path.get_file())
		ship.free()

func test_the_weapons_of_a_specialist_have_the_colors_of_its_role():
	for path in SPECIALISTS:
		var ship = load(path).instantiate()
		var weapons = ship.get_node("Turrets").get_children() if ship.has_node("Turrets") else []
		assert_eq(weapons.is_empty(), SPECIALISTS[path] == null, path.get_file())
		for weapon in weapons:
			assert_eq(weapon.get_node("Icon").texture, SPECIALISTS[path], path.get_file())
			assert_null(weapon.get_node("Icon").material, path.get_file())
		ship.free()

func test_an_ordinary_ship_gets_the_contour():
	var ship = TransportShipScene.instantiate()
	add_child(ship)
	_assert_contour_follows_selection(ship, "TransportShip")
	ship.free()
