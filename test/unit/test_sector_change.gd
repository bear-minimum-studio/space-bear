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
	var formation = _places(ships, first_world)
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
	for ship in ships:
		assert_eq(ship.get_parent(), new_world.flock)
	_assert_same_places(_places(ships, new_world), formation)

## Where the ships are from the mothership: x along the sector's route, y across
func _places(ships: Array, world: AbstractWorld) -> Array:
	return ships.map(func(ship):
		return (ship.global_position - world.mother_ship.global_position).rotated(-world._route_heading.angle()))

func _assert_same_places(places: Array, expected: Array):
	assert_eq(places.size(), expected.size())
	for i in places.size():
		assert_true(places[i].distance_to(expected[i]) < 5.0,
			"ship %d is at %s in the formation instead of %s" % [i, places[i], expected[i]])

## Whatever happened to the fleet on the way, down to the way the wormhole swallowed it
func test_a_messed_up_fleet_is_back_in_formation_in_the_next_sector():
	var ships = _civilian_ships().filter(func(s): return not s is MotherShip)
	var formation = _places(ships, game.world)
	for ship in ships + [game.world.mother_ship]:
		ship.behavior.target_position = game.world.wormhole.global_position
	for ship in ships:
		ship.global_position += Vector2.from_angle(randf() * TAU) * 400.0
		ship.enter_wormhole()
		ship.rotation = randf() * TAU
		ship.park_after_jump()
	game.world.mother_ship.enter_wormhole()
	game.world.mother_ship.rotation += 2.0

	await game._level_change()

	# It sails on, in formation
	var start = game.world.mother_ship.global_position
	await get_tree().create_timer(1.0).timeout
	assert_true((game.world.mother_ship.global_position - start).dot(game.world._route_heading) > 15.0, "the fleet moves on")
	_assert_same_places(_places(ships, game.world), formation)
	for ship in ships + [game.world.mother_ship]:
		assert_true(absf(angle_difference(ship.rotation, game.world._route_heading.angle())) < 0.05,
			"%s faces the route" % ship.name)

## The ships behind a lost one move up, in the same order
func test_the_gap_left_by_a_lost_ship_is_filled():
	var ships = _civilian_ships().filter(func(s): return not s is MotherShip)
	ships.sort_custom(func(a, b): return a.formation_rank < b.formation_rank)
	var formation = _places(ships, game.world)
	ships.pop_front().free()

	await game._level_change()

	assert_eq(ships.map(func(s): return s.formation_rank), range(ships.size()))
	_assert_same_places(_places([ships[0]], game.world), [formation[0]])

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
