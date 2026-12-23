extends TestCase

## The fuel burnt by the jumps, and the choice of the route to the next sector

var game: Node2D

func before_each():
	FlockResources.reset()

func after_each():
	get_tree().paused = false
	Engine.time_scale = 1.0
	if is_instance_valid(game):
		game.free()
	WorldReference.current_world = null
	FlockResources.reset()

func _start(sector: String):
	game = load("res://test/sectors/%s.tscn" % sector).instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	await Events.game_ready

func _pick(index: int):
	game.route_choice.opened.connect(func(routes): game.route_choice.pick(routes[index]), CONNECT_ONE_SHOT)

func _ranks() -> Array:
	var ranks = game.world.civilians().map(func(ship): return ship.formation_rank)
	ranks.sort()
	return ranks

func test_the_first_route_leads_to_the_usual_sector():
	await _start("Sector3")
	var ships = game.world.civilians().size()
	_pick(0)
	await game._level_change()
	assert_eq(game.world.scene_file_path, "res://world/World3.tscn")
	assert_eq(FlockResources.fuel, FlockResources.initial_fuel - 3)
	assert_eq(game.world.civilians().size(), ships, "enough fuel: nobody is left behind")
	assert_eq(game._civilians_left_behind, 0)

func test_the_raid_is_a_detour_to_the_same_sector():
	await _start("Sector3")
	_pick(1)
	await game._level_change()
	assert_eq(game.world.scene_file_path, "res://world/WorldRefinery.tscn")
	assert_eq(game.sector_label.text, "Sector 4")
	assert_eq(FlockResources.fuel, FlockResources.initial_fuel - 1)
	assert_false(get_tree().paused)

func test_the_last_ships_are_left_behind_without_fuel():
	await _start("Sector5")
	FlockResources.set_fuel(1)
	var ships = game.world.civilians()
	ships.sort_custom(func(a, b): return a.formation_rank < b.formation_rank)
	var last_ones = ships.slice(-2)
	var kept = ships.slice(0, -2)
	var civilians = game._count_civilians()
	var passengers = last_ones[0].number_of_passengers + last_ones[1].number_of_passengers
	await game._level_change()
	assert_eq(game.current_world, 5, "the jump still happens")
	assert_eq(FlockResources.fuel, 0, "never below zero")
	assert_eq(game.world.civilians().size(), kept.size())
	for ship in kept:
		assert_true(is_instance_valid(ship))
	assert_eq(game._count_civilians(), civilians - passengers)
	assert_eq(game._civilians_left_behind, passengers, "they count in the ending")
	assert_eq(_ranks(), range(kept.size()), "no gap in the formation")
	assert_true("left behind" in game.level_change.losses_label.text)

func test_the_mothership_jumps_even_with_no_fleet_left():
	await _start("Sector5")
	FlockResources.set_fuel(0)
	game.ships_per_missing_fuel = 100
	await game._level_change()
	assert_eq(game.current_world, 5)
	assert_eq(game.world.civilians().size(), 0)
	assert_not_null(game.world.mother_ship)

func test_the_pilot_takes_the_fuel_tanks():
	await _start("Sector4Raid")
	assert_eq(FlockResources.fuel, 3)
	var tanks = get_tree().get_nodes_in_group(Groups.FUEL)
	assert_eq(tanks.size(), 3)
	game.world.player.health_system.invulnerable = true
	game.world.player.global_position = tanks[0].global_position
	await get_tree().create_timer(0.3).timeout
	assert_eq(FlockResources.fuel, 4)
	assert_eq(get_tree().get_nodes_in_group(Groups.FUEL).size(), 2)

func test_the_sentries_stay_at_their_post():
	await _start("Sector4Raid")
	var sentry = game.world.get_node("Enemies/Sentry1")
	var post = sentry.global_position
	await get_tree().create_timer(1.0).timeout
	assert_true(sentry.global_position.distance_to(post) < 1.0)

func test_the_cards_tell_what_each_route_costs():
	await _start("Sector3")
	FlockResources.set_fuel(1)
	var choice = game.route_choice
	var texts = []
	choice.opened.connect(func(routes):
		for card in choice.cards.get_children():
			texts.append(card.loss_label.text if card.loss.visible else "")
		choice.cards.get_child(1).pressed.emit.call_deferred(), CONNECT_ONE_SHOT)
	await game._level_change()
	assert_eq(texts, ["-2", ""])
	assert_eq(game.world.scene_file_path, "res://world/WorldRefinery.tscn", "pressing a card picks its route")

func test_the_hud_shows_the_fuel_only_when_the_next_jump_takes_some():
	await _start("Sector5")
	assert_true(game.fuel_hud.visible)
	assert_eq(game.fuel_hud.label.text, "2/3")
	game.free()
	await _start("Sector6")
	assert_false(game.fuel_hud.visible)

func test_the_gauges_follow_the_card_with_the_focus():
	await _start("Sector3")
	var choice = game.route_choice
	var full = func(gauge): return gauge.get_children().filter(func(icon): return icon.visible and icon.modulate.a == 1.0).size()
	var seen = []
	choice.opened.connect(func(routes):
		for card in choice.cards.get_children():
			card.grab_focus()
			seen.append([full.call(choice.fuel_gauge), full.call(choice.later_gauge)])
		choice.pick(routes[0]), CONNECT_ONE_SHOT)
	await game._level_change()
	assert_eq(seen, [[1, 1], [3, 3]])
