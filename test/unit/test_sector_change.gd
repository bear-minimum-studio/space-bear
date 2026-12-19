extends TestCase

## Plays the real game scene through one sector change

var game: Node2D

func before_each():
	FlockResources.reset()
	game = load("res://game/Game.tscn").instantiate()
	# As the main scene: paused with the tree (the test runner itself never pauses)
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	await Events.game_ready

func after_each():
	get_tree().paused = false
	Engine.time_scale = 1.0
	game.free()
	WorldReference.current_world = null
	FlockResources.reset()

func _civilian_ships() -> Array:
	return get_tree().get_nodes_in_group("flock").filter(func(s): return s is AbstractCivilianShip)

func test_the_fleet_and_the_player_move_to_the_next_sector():
	var first_world = game.world
	var mother_ship = first_world.mother_ship
	var player = first_world.player
	var ships = _civilian_ships()
	var civilians = game._count_civilians()
	var formation = ships.map(func(s): return s.global_position - mother_ship.global_position)
	FlockResources.earn_resources(25)
	var resources = FlockResources.get_resources()

	await game._level_change()

	assert_eq(game.current_world, 1)
	assert_false(is_instance_valid(first_world), "the first sector is freed")
	var new_world = game.world
	assert_eq(WorldReference.current_world, new_world)
	assert_eq(new_world.get_parent(), game)
	assert_false(get_tree().paused, "the game goes on")

	assert_eq(new_world.mother_ship, mother_ship, "the same mothership leads the fleet")
	assert_eq(new_world.player, player, "the same pilot")
	assert_eq(player.get_parent(), new_world)
	assert_true(player.controls_enabled, "the player has control again")

	assert_eq(_civilian_ships().size(), ships.size(), "every ship made it")
	assert_eq(game._count_civilians(), civilians, "every civilian made it")
	assert_eq(game._civilians_at_sector_start, civilians)
	assert_eq(FlockResources.get_resources(), resources, "the fleet keeps its resources")
	for i in ships.size():
		assert_eq(ships[i].get_parent(), new_world.flock)
		var offset = ships[i].global_position - mother_ship.global_position
		assert_true(offset.distance_to(formation[i]) < 5.0, "ship %d keeps its place in the formation" % i)

## The next sector comes with its own empty fleet and pilot: they are replaced, not kept aside
func test_the_next_sector_leaves_no_fleet_or_pilot_behind():
	await game._level_change()
	await next_frame()
	var left_behind = Node.get_orphan_node_ids() \
		.map(func(id): return instance_from_id(id)) \
		.filter(func(node): return node is Player or (node != null and node.name == "Flock"))
	assert_eq(left_behind.size(), 0, "orphan nodes %s" % [left_behind])
	for node in left_behind:
		node.free()
