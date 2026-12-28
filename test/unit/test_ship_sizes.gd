extends TestCase

## Next to the mothership, a transport is as big as in the game, there and on the end screen
func test_the_transports_have_the_same_size_as_in_the_game():
	var transport = load("res://ships/civilians/transport-ship/TransportShip.tscn").instantiate()
	var mother_ship = load("res://ships/mother-ship/MotherShip.tscn").instantiate()
	var texture = transport.get_node("Ship").texture
	var ratio = transport.get_node("Ship").scale.x / mother_ship.get_node("Ship").scale.x
	transport.free()
	mother_ship.free()

	var cinematic = load("res://cinematics/prologue/Prologue.tscn").instantiate()
	var fleet = cinematic.get_node("World/Fleet")
	var in_prologue = fleet.get_node("Civilians").get_children().filter(func(s): return s.texture == texture)
	assert_true(in_prologue.size() > 0)
	for ship in in_prologue:
		assert_almost_eq(ship.ship_scale / fleet.get_node("Mothership").ship_scale, ratio)
	cinematic.free()

	var level_end = load("res://ui/level-end/LevelEnd.tscn").instantiate()
	var convoy = level_end.get_node("Backdrop/Convoy")
	var at_the_end = convoy.get_node("Escorts").get_children().filter(func(s): return s.texture == texture)
	assert_true(at_the_end.size() > 0)
	for ship in at_the_end:
		assert_almost_eq(ship.scale.x / convoy.get_node("MotherShip").scale.x, ratio)
	level_end.free()
