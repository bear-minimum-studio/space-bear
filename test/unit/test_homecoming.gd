extends TestCase

## After the last sector, the fleet joins the others and flies to its planet, then the end screen comes

var game: Node2D

func before_each():
	FlockResources.reset()
	game = load("res://test/sectors/Sector6.tscn").instantiate()
	# As the main scene: paused with the tree (the test runner itself never pauses)
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	game.keep_record = false
	add_child(game)
	await Events.game_ready

func after_each():
	get_tree().paused = false
	Engine.time_scale = 1.0
	game.free()
	WorldReference.current_world = null
	FlockResources.reset()

func test_the_fleet_flies_home_before_the_end_screen():
	var civilians = game._count_civilians()
	var left_behind = game._count_left_behind()
	await game._level_change()
	var home = game.world
	assert_true(home is Homecoming)
	assert_false(game.level_end.visible, "the end screen waits")
	assert_eq(game._count_civilians(), civilians, "the ships of the other fleets don't count")
	assert_eq(get_tree().get_nodes_in_group(Groups.ENEMY).size(), 0)
	assert_false(home.fleet_alert.on_alert)
	for ui in game.arrival.gameplay_ui:
		assert_almost_eq(ui.modulate.a, 0.0, 0.01, "%s is hidden" % ui.name)

	# The wide shot, then the pilot flies along
	assert_false(home.player.controls_enabled)
	var start = home.mother_ship.global_position
	while not home.player.controls_enabled:
		await next_frame()
	assert_true(home.mother_ship.global_position.x - start.x > 200.0, "the fleet flies to the planet")
	assert_almost_eq(home.camera.zoom.x, home.camera.initial_zoom.x, 0.01)
	assert_false(home.has_arrived, "some time to fly along")

	# Nearly there
	home.arrival_distance = 100000.0
	while not game.level_end.visible:
		await next_frame()
	assert_eq(game.level_end.saved_label.text, "%d civilians saved, %d left behind" % [civilians, left_behind],
		"the pilot didn't go and get the castaways of the last sector")
	assert_true(game.is_run_over)

func test_a_fleet_without_civilians_gets_home_too():
	for ship in game.world.civilians():
		ship.free()
	await game._level_change()
	assert_true(game.world is Homecoming)
	assert_true(game.world.mother_ship.speed > 60.0)
