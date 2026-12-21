extends TestCase

const TurretShipScene = preload("res://npc/civilians/TurretShip.tscn")
const TransportShipScene = preload("res://npc/civilians/TransportShip.tscn")

func _check_selection(scene: PackedScene, uses_parent_at_rest: bool):
	var ship = scene.instantiate()
	add_child(ship)
	var sprite = ship.get_node("Ship")
	assert_eq(sprite.use_parent_material, uses_parent_at_rest, "before the selection")
	ship.select()
	assert_true(sprite.use_parent_material, "the contour shows on the sprite")
	assert_eq(ship.material, ship.contour_material)
	ship.unselect()
	assert_eq(sprite.use_parent_material, uses_parent_at_rest, "after the selection")
	ship.free()

func test_a_specialist_gets_the_contour_then_its_role_color_back():
	_check_selection(TurretShipScene, false)

func test_an_ordinary_ship_gets_the_contour():
	_check_selection(TransportShipScene, true)
