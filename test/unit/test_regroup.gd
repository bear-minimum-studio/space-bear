extends TestCase

## The first sector: the fleet comes out of the jump scattered, the pilot brings every ship back

var game: Node2D
var world: AbstractWorld
var regroup: FleetRegroup

func before_each():
	FlockResources.reset()
	game = load("res://game/Game.tscn").instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	await Events.game_ready
	world = game.world
	regroup = world.regroup

func after_each():
	get_tree().paused = false
	Engine.time_scale = 1.0
	game.free()
	WorldReference.current_world = null
	FlockResources.reset()

func _stranded() -> Array:
	return regroup.stranded()

## Flies the pilot right next to the ship, and lets a physics frame pass
func _fly_to(ship: Node2D):
	world.player.global_position = ship.global_position
	await get_tree().physics_frame
	await get_tree().physics_frame

func test_the_first_sector_starts_scattered():
	assert_not_null(regroup, "the first sector has stranded ships")
	assert_true(_stranded().size() >= 6)
	for ship in _stranded():
		assert_false(ship.is_in_group("flock"), "a stranded ship is not part of the fleet yet")
		assert_false(ship.is_in_group("ally"))
	var mother_ship = world.mother_ship
	assert_true(mother_ship.behavior.target_position.distance_to(mother_ship.global_position) < 1.0,
		"the mothership waits")

func test_the_objective_counts_every_stranded_ship():
	var rescue = world.objectives.filter(func(o): return o.type == Objective.Type.RESCUE_SHIPS)
	assert_eq(rescue.size(), 1)
	assert_eq(rescue[0].target_count, regroup.stranded_count())

func test_a_ship_joins_the_fleet_when_the_pilot_comes_close():
	var ship = _stranded()[0]
	var civilians = game._count_civilians()
	var already_there = world.flock.get_children()
	var far_away = _stranded().filter(func(other):
		return other.global_position.distance_to(ship.global_position) > regroup.rescue_radius * 2.0)
	await _fly_to(ship)
	assert_true(ship.is_in_group("flock"))
	assert_true(ship.is_in_group("ally"))
	assert_eq(ship.get_parent(), world.flock)
	var rescued = world.flock.get_children().filter(func(s): return not s in already_there)
	assert_true(rescued.size() >= 1)
	assert_true(far_away.all(func(other): return other.is_in_group(Groups.STRANDED)),
		"the ships far from the pilot stay stranded")
	var passengers = rescued.reduce(func(total, s): return total + s.number_of_passengers, 0)
	assert_eq(game._count_civilians(), civilians + passengers, "their civilians count")
	assert_eq(game._rescued_in_sector, passengers,
		"the next warp screen tells how many were rescued")

func test_the_rescued_ships_take_places_behind_the_mothership():
	var mother_ship = world.mother_ship
	var heading = Vector2.from_angle(mother_ship.rotation)
	var places = []
	var rescued = _stranded()
	for ship in rescued:
		regroup.rescue(ship)
	# Once they are all there: some change places on the way, to guard the rear
	for ship in rescued:
		var place: Vector2 = ship.behavior.target_position - mother_ship.global_position
		assert_true(place.dot(-heading) > 100.0, "behind the mothership")
		assert_true(absf(place.dot(heading.orthogonal())) < world.fleet_formation.columns * world.fleet_formation.cell_size * world.fleet_formation.loose_spacing / 2.0,
			"no wider than a row")
		places.append(place)
	var behind = places.map(func(p): return p.dot(-heading))
	assert_true(behind.max() - behind.min() > world.fleet_formation.cell_size * 3, "in several rows")
	for i in places.size():
		for j in range(i + 1, places.size()):
			assert_true(places[i].distance_to(places[j]) > world.fleet_formation.cell_size * 0.4, "places %d and %d overlap" % [i, j])

## The transports are slow and unarmed: small ships close the march, whoever joins last
func test_no_transport_is_last_in_the_fleet():
	_assert_rear_guard()
	for ship in _stranded():
		regroup.rescue(ship)
		_assert_rear_guard()
	world.line_up_fleet()
	_assert_rear_guard()

## The fleet sets off as soon as they join: a ship sent to guard the rear then would be left alone behind.
## The guard is back in the next sector.
func test_the_latecomers_do_not_send_anyone_back():
	for ship in _stranded():
		regroup.rescue(ship)
	var latecomers = _latecomers()
	var cells = {}
	for ship in world.civilians():
		cells[ship] = ship.formation_cells
	await _wait_until(func(): return latecomers.all(func(s): return s.is_in_group("flock")))
	for ship in cells:
		assert_eq(ship.formation_cells, cells[ship], "%s stays in its place" % ship.name)
	world.line_up_fleet()
	_assert_rear_guard()

func _assert_rear_guard():
	var ships = world.civilians()
	var line = 0
	for ship in ships:
		if ship.formation_cells.size != Vector2i.ONE:
			line = maxi(line, ship.formation_cells.end.y)
	var guards = ships.filter(func(ship): return ship.formation_cells.position.y >= line)
	assert_true(guards.size() >= world.fleet_formation.rear_guard, "only %d ships behind the last transport" % guards.size())
	for i in ships.size():
		for j in range(i + 1, ships.size()):
			assert_false(ships[i].formation_cells.intersects(ships[j].formation_cells),
				"%s and %s overlap" % [ships[i].name, ships[j].name])

func test_a_transport_takes_more_room_than_a_small_ship():
	var sizes = {}
	for ship in _stranded():
		sizes[ship.scene_file_path.get_file()] = world.fleet_formation.cells_for(ship)
	assert_eq(sizes["CivilianShip.tscn"], Vector2i.ONE)
	var transport: Vector2i = sizes["TransportShip.tscn"]
	assert_true(transport.x > 1 and transport.y > 1)

func test_rows_fill_from_the_front_and_the_middle():
	var grid = FleetGrid.new(5)
	assert_eq(grid.take(Vector2i.ONE), Rect2i(2, 0, 1, 1), "the middle of the first row")
	assert_eq(grid.take(Vector2i.ONE).position.y, 0)

## A big ship skips a row where too little room is left: that room goes to the next small ship
func test_a_big_ship_skips_a_row_too_full_for_it():
	var grid = FleetGrid.new(5)
	for i in 4:
		grid.take(Vector2i.ONE)
	var big = grid.take(Vector2i(2, 2))
	assert_eq(big.position.y, 1, "on the next rows")
	assert_eq(grid.take(Vector2i.ONE).position.y, 0, "the hole left in the first row is filled")

func _latecomers() -> Array:
	return regroup.get_node("Latecomers").get_children()

## Lets the game run fast until the condition is true, or a while has passed
func _wait_until(condition: Callable, seconds := 20.0):
	Engine.time_scale = 4.0
	var deadline = Time.get_ticks_msec() + seconds * 1000.0 / Engine.time_scale
	while not condition.call() and Time.get_ticks_msec() < deadline:
		await get_tree().physics_frame
	Engine.time_scale = 1.0

func test_some_ships_start_with_the_mothership_in_formation():
	var mother_ship = world.mother_ship
	var heading = Vector2.from_angle(mother_ship.rotation)
	var with_mothership = world.flock.get_children().filter(func(s): return s != mother_ship)
	assert_true(with_mothership.size() >= 5)
	for ship in with_mothership:
		assert_true(ship.is_in_group("flock"))
		var place: Vector2 = ship.global_position - mother_ship.global_position
		assert_true(place.dot(-heading) > 100.0, "already in place, behind the mothership")
		assert_true(ship.behavior.target_position.distance_to(ship.global_position) < 1.0, "and waits there")

func test_the_latecomers_wait_out_of_play():
	assert_true(_latecomers().size() > 0)
	for ship in _latecomers():
		assert_false(ship.visible)
		assert_false(ship.is_in_group("flock"))
		assert_eq(ship.process_mode, Node.PROCESS_MODE_DISABLED)
	assert_eq(regroup.stranded_count(), _stranded().size(), "they are not part of the objective")

func test_the_latecomers_jump_in_once_the_stranded_ships_are_back():
	var latecomers = _latecomers()
	for ship in _stranded():
		regroup.rescue(ship)
	await _wait_until(func(): return latecomers.all(func(s): return s.is_in_group("flock")))
	for ship in latecomers:
		assert_true(ship.is_in_group("flock"), "they join the fleet")
		assert_true(ship.visible)
		assert_eq(ship.get_parent(), world.flock)
		assert_true(ship.global_position.distance_to(world.player.global_position) < 1000.0,
			"they come out near the pilot, on screen")
		assert_null(ship.get_node_or_null("UI/SpeechBubble"), "the commander announced them: they say nothing")

func test_the_fleet_sets_off_once_every_ship_is_back():
	var mother_ship = world.mother_ship
	var latecomers = _latecomers()
	for ship in _stranded():
		regroup.rescue(ship)
	await get_tree().physics_frame
	assert_false(regroup.is_regrouped(), "the latecomers are still to come")
	await _wait_until(func(): return latecomers.all(func(s): return s.is_in_group("flock")))
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(regroup.is_regrouped(), "without waiting for them to be in place")
	await regroup.fleet_regrouped
	await next_frame()
	var to_wormhole = world.wormhole.global_position - mother_ship.global_position
	var to_target = mother_ship.behavior.target_position - mother_ship.global_position
	assert_true(to_target.length() > 100.0 and to_target.normalized().dot(to_wormhole.normalized()) > 0.99,
		"the fleet heads for the wormhole")

func test_a_ship_can_say_something_above_its_head():
	var ship = _stranded()[0]
	var bubble = SpeechBubble.say(ship, "Help!")
	assert_eq(bubble.get_parent(), ship.get_node("UI"), "upright, above the ship")
	var other = SpeechBubble.say(ship, "Over here!")
	assert_false(is_instance_valid(bubble), "a new line replaces the previous one")
	assert_eq(ship.get_node("UI").get_children().filter(func(n): return n is SpeechBubble).size(), 1)
	other.free()

## One voice at a time: no call for help while the commander speaks
func test_stranded_ships_keep_quiet_while_the_commander_speaks():
	var ship = _stranded()[0]
	world.player.global_position = ship.global_position + Vector2(regroup.rescue_radius * 2.0, 0)
	world.bark("Meteors to port!")
	regroup._call_timer = regroup.call_interval
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(world.is_barking())
	assert_eq(get_tree().get_nodes_in_group(SpeechBubble.GROUP).size(), 1, "only the commander")
	assert_null(ship.get_node_or_null("UI/SpeechBubble"))
