extends TestCase

## The game starts in the right sector, whether it comes from the prologue or from a preset

var game: Node2D

func before_each():
	FlockResources.reset()

func after_each():
	get_tree().paused = false
	Engine.time_scale = 1.0
	game.free()
	WorldReference.current_world = null
	FlockResources.reset()

func _start(scene_path: String):
	game = load(scene_path).instantiate()
	# As the main scene: paused with the tree (the test runner itself never pauses)
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	await Events.game_ready

func test_the_prologue_ends_on_an_establishing_shot():
	Prologue._warp_pending = true
	await _start("res://game/Game.tscn")
	assert_false(get_tree().paused)
	assert_true(game.world.player.controls_enabled, "the player has control")
	assert_eq(game.arrival.gameplay_ui.size(), 5)
	for ui in game.arrival.gameplay_ui:
		assert_almost_eq(ui.modulate.a, 1.0, 0.01, "%s is back" % ui.name)
	assert_almost_eq(game.world.camera.zoom.x, game.world.camera.initial_zoom.x, 0.01)
	assert_true(game.world.camera.focus_offset.length() < 1.0, "back on the pilot")

## test/sectors/SectorN.tscn opens the sector shown as "Sector N", with its ore and its fleet in line
func test_the_sector_presets():
	for number in range(2, 7):
		var preset = "Sector%d" % number
		if game != null:
			game.free()
			FlockResources.reset()
		await _start("res://test/sectors/%s.tscn" % preset)
		assert_eq(game.sector_label.text, "Sector %d" % number, preset)
		assert_eq(FlockResources.get_resources(), game.starting_ore, preset)
		var ships = game.world.civilians()
		assert_true(ships.size() > 5, "%s has a fleet" % preset)
		var mother_ship = game.world.mother_ship
		for ship in ships:
			assert_true((ship.global_position - mother_ship.global_position).dot(game.world.route_heading) < -100.0,
				"%s: %s is behind the mothership" % [preset, ship.name])
