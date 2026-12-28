extends TestCase

func _assert_complete(looks: Array[LayeredLook], count: int, owner_name: String):
	assert_eq(looks.size(), count, owner_name)
	for look in looks:
		assert_not_null(look.texture, owner_name)
		assert_not_null(look.overlay, owner_name)

func test_every_look_has_its_two_textures():
	var ship = load("res://ships/civilians/civilian-ship/CivilianShip.tscn").instantiate()
	_assert_complete(ship.looks, 6, "civilian ship")
	ship.free()
	var asteroid = load("res://world/asteroids/Asteroid.tscn").instantiate()
	_assert_complete(asteroid.looks, 3, "asteroid")
	asteroid.free()
	var prologue = load("res://cinematics/prologue/Prologue.tscn").instantiate()
	var homeworld = prologue.get_node("World/Homeworld")
	_assert_complete(homeworld.enemy_looks, 3, "enemy fighters")
	var defender: Array[LayeredLook] = [homeworld.defender_look]
	_assert_complete(defender, 1, "defender")
	prologue.free()

func test_a_ship_wears_the_two_textures_of_one_look():
	for i in 10:
		var ship = load("res://ships/civilians/civilian-ship/CivilianShip.tscn").instantiate()
		add_child(ship)
		assert_true(ship.looks.any(func(look):
			return look.texture == ship.ship.texture and look.overlay == ship.flammes.texture))
		ship.free()
