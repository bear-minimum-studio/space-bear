extends TestCase

const TurretShipScene = preload("res://ships/civilians/TurretShip.tscn")
const TransportShipScene = preload("res://ships/civilians/TransportShip.tscn")

func test_a_specialist_keeps_its_role_color_under_the_contour():
	var ship = TurretShipScene.instantiate()
	add_child(ship)
	var sprite = ship.get_node("Ship")
	var livery = sprite.material
	ship.select()
	assert_false(sprite.use_parent_material, "the hull has its own contour")
	assert_eq(sprite.material.get_shader_parameter("width"), ship.contour_material.get_shader_parameter("width"), "the contour shows")
	assert_true(sprite.material.get_shader_parameter("use_ramp"), "the contour is painted with the livery")
	assert_eq(sprite.material.get_shader_parameter("ramp"), livery.get_shader_parameter("ramp"), "the colors of the livery")
	assert_eq(sprite.material.get_shader_parameter("ramp_strength"), livery.get_shader_parameter("ramp_strength"), "as strong as the livery")
	assert_eq(ship.material, ship.contour_material, "the flames keep their own colors")
	ship.unselect()
	assert_eq(sprite.material, livery, "after the selection")
	ship.free()

func test_an_ordinary_ship_gets_the_contour():
	var ship = TransportShipScene.instantiate()
	add_child(ship)
	var sprite = ship.get_node("Ship")
	ship.select()
	assert_true(sprite.use_parent_material, "the contour shows on the sprite")
	assert_eq(ship.material, ship.contour_material)
	ship.unselect()
	assert_true(ship.material == null, "no contour after the selection")
	ship.free()
