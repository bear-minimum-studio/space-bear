extends TestCase

## Every sector of the game, in order
func _worlds() -> Array:
	var game = load("res://game/Game.tscn").instantiate()
	var worlds = game.worlds.duplicate()
	game.free()
	return worlds

func test_the_game_has_sectors():
	assert_true(_worlds().size() > 0)

## The "Nodes" of AbstractWorld are there before the sector enters the tree: the level change and the generator need them
func test_every_sector_has_its_nodes():
	for world_scene in _worlds():
		var world = world_scene.instantiate()
		var sector = world_scene.resource_path.get_file()
		for node in ["player", "camera", "flock", "mother_ship", "wormhole", "asteroids", "enemies", "background",
				"event_spawner", "evacuation", "fleet_alert"]:
			assert_not_null(world.get(node), "%s has no %s" % [sector, node])
		world.free()

func test_sector_events_are_valid():
	for world_scene in _worlds():
		var world = world_scene.instantiate()
		var sector = world_scene.resource_path.get_file()
		for event in world.events:
			assert_true(event.at_progress >= 0.0 and event.at_progress <= 1.0, "%s: event outside the route" % sector)
		for event in world.events + world.get_node("Evacuation").horde:
			for enemy in event.enemies:
				assert_not_null(enemy, "%s: an event spawns an empty enemy" % sector)
		for objective in world.objectives:
			assert_ne(objective.text, "", "%s: objective without text" % sector)
		world.free()

## scroll_base_offset is divided by the camera's zoom: the background would slide when the camera zooms
func test_the_backgrounds_are_moved_with_place():
	for world_scene in _worlds():
		var world = world_scene.instantiate()
		var background = world.get_node("ParallaxBackground")
		assert_eq(background.scroll_base_offset, Vector2.ZERO, world_scene.resource_path.get_file())
		world.free()
