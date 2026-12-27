extends TestCase

## The fleet on its way, in formation: an upgraded ship flies to the place of its new role

var world: AbstractWorld

func before_each():
	FlockResources.reset()
	world = load("res://world/World2.tscn").instantiate()
	var flock = world.get_node("Flock")
	for i in 14:
		var ship = load("res://ships/civilians/CivilianShip.tscn").instantiate()
		# As in the game, the ships are ready before the sector is
		add_child(ship)
		remove_child(ship)
		flock.add_child(ship)
	world.line_up_fleet()
	add_child(world)
	# Nobody to fight on the way
	for enemy in world.enemies.get_children():
		enemy.free()
	for i in 10:
		await get_tree().physics_frame

func after_each():
	Engine.time_scale = 1.0
	world.free()
	WorldReference.current_world = null
	FlockResources.reset()

func _upgrade(ship: AbstractCivilianShip, scene_name: String) -> AbstractCivilianShip:
	var rank = ship.formation_rank
	var element = ShipCatalogResourceElement.new()
	element.scene = load("res://ships/civilians/%s.tscn" % scene_name)
	ship.upgrade(element)
	return _ship(rank)

func _ship(rank: int) -> AbstractCivilianShip:
	return Helpers.find_in_array(world.civilians(), func(ship):
		return ship.formation_rank == rank and not ship.is_queued_for_deletion())

func _cells() -> Dictionary:
	var cells = {}
	for ship in world.civilians():
		if not ship.is_queued_for_deletion():
			cells[ship.formation_rank] = ship.formation_cells
	return cells

func _in_the_middle(row: int) -> AbstractCivilianShip:
	return _at(Vector2i(1, row))

func _at(cell: Vector2i) -> AbstractCivilianShip:
	return Helpers.find_in_array(world.civilians(), func(ship):
		return ship.formation_cells.position == cell and not ship.is_queued_for_deletion())

func _wait_until_in_place(seconds: float) -> bool:
	Engine.time_scale = 4.0
	for i in int(seconds * Engine.physics_ticks_per_second / Engine.time_scale):
		await get_tree().physics_frame
		if world.civilians().all(func(ship): return ship.behavior.is_in_place()):
			return true
	return false

func test_a_new_turret_ship_swaps_with_a_ship_on_the_edge_of_its_row():
	var before = _cells()
	var turret = _upgrade(_in_the_middle(1), "TurretShip")
	var after = _cells()
	assert_eq(turret.formation_cells.position.y, 1, "in the same row")
	assert_true(turret.formation_cells.position.x in [0, 3], "on the edge")
	var moved = after.keys().filter(func(rank): return after[rank] != before[rank])
	assert_eq(moved.size(), 2, "only the two ships that swap move")
	assert_false(turret.behavior.is_in_place(), "it still has to fly there")
	var start = world.mother_ship.global_position
	assert_true(await _wait_until_in_place(10.0), "they get there")
	assert_true(world.mother_ship.global_position.distance_to(start) > 10.0, "while the fleet moves on")

func test_a_new_turret_ship_already_on_the_edge_stays_there():
	# Another one on the same side: the other side would need it more
	for row in [0, 1]:
		var before = _cells()
		_upgrade(_at(Vector2i(0, row)), "TurretShip")
		assert_eq(_cells(), before, "nobody moves")

func test_a_ship_that_grows_gets_room():
	var healer = _upgrade(_in_the_middle(1), "SmallHealingShip")
	assert_true(healer.formation_cells.position.x in [1, 2])
	await next_frame()
	healer = _upgrade(healer, "HealingShip")
	assert_eq(healer.formation_cells.size, Vector2i(2, 2))
	var cells = _cells().values()
	for i in cells.size():
		for j in range(i + 1, cells.size()):
			assert_false(cells[i].intersects(cells[j]), "%s and %s overlap" % [cells[i], cells[j]])
	assert_true(await _wait_until_in_place(20.0), "every ship gets to its place")

func test_a_transport_becomes_a_big_ship_without_moving_anyone():
	var transport = _upgrade(_in_the_middle(1), "TransportShip")
	for big_ship in ["ShieldShip", "ShieldShip2", "HealingShip", "HealingShip2", "CruiserShip", "CruiserShip2"]:
		await next_frame()
		var before = _cells()
		var upgraded = _upgrade(transport, big_ship)
		assert_eq(_cells(), before, "%s: nobody moves" % big_ship)
		transport = upgraded

func test_the_fleet_keeps_its_shape_on_the_way():
	Engine.time_scale = 4.0
	for i in 120:
		await get_tree().physics_frame
	for ship in world.civilians():
		var place = world.mother_ship.global_position + world.fleet_formation.place_of(ship, world.route_heading, true)
		assert_true(ship.global_position.distance_to(place) < 5.0, "%s is %s off" % [ship.name, ship.global_position - place])

## How far the fleet spreads behind the mothership
func _length() -> float:
	return world.civilians().map(func(ship):
		return (world.mother_ship.global_position - ship.global_position).dot(world.route_heading)).max()

func _announcement() -> Node:
	return world.mother_ship.get_node_or_null("UI/SpeechBubble")

func test_an_alert_during_the_arrival_is_announced_once_the_sector_starts():
	world.fleet_alert._set_alert(true)
	assert_null(_announcement(), "nobody is there to see it yet")
	world.started = true
	world._announce_alert()
	assert_not_null(_announcement())

func test_the_announcement_stays_on_screen_when_the_mothership_is_not():
	world.started = true
	world.player.global_position = world.mother_ship.global_position + Vector2(0, 6000)
	world.camera.reset_smoothing()
	await next_frame()
	world.fleet_alert._set_alert(true)
	await next_frame()
	await next_frame()
	var bubble = _announcement()
	var on_screen = bubble.get_global_transform_with_canvas().origin
	assert_true(world.get_viewport_rect().has_point(on_screen), "the bubble is at %s on screen" % on_screen)
	assert_false(bubble.tail.visible, "nothing to point at")

## An enemy that far ahead of the mothership. It neither moves nor shoots.
func _add_enemy(scene_name: String, distance: float) -> Node2D:
	var enemy = load("res://ships/enemies/%s.tscn" % scene_name).instantiate()
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	world.enemies.add_child(enemy)
	enemy.global_position = world.mother_ship.global_position + world.route_heading * distance
	return enemy

func _let_the_alert_see():
	for i in 3:
		await get_tree().physics_frame

func test_the_fleet_closes_ranks_when_an_enemy_comes_then_spreads_out():
	world.started = true
	var cells = _cells()
	var loose = _length()
	var alert = world.fleet_alert
	var enemy = _add_enemy("BaseEnemy", 3000.0)
	await _let_the_alert_see()
	assert_false(alert.on_alert, "too far")
	assert_null(_announcement())

	enemy.global_position = world.mother_ship.global_position + world.route_heading * 600.0
	await _let_the_alert_see()
	assert_true(alert.on_alert)
	assert_not_null(_announcement(), "the mothership announces it")
	assert_true(await _wait_until_in_place(8.0), "the ships get to their closer places")
	assert_true(_length() < loose - 50.0, "the fleet is shorter: %s instead of %s" % [_length(), loose])

	alert.calm_delay = 0.0
	enemy.global_position = world.mother_ship.global_position \
		+ world.route_heading * (alert.attack_distance + enemy.speed * (alert.calm_time - 3.0))
	await _let_the_alert_see()
	assert_true(alert.on_alert, "the next enemies are on their way")
	enemy.free()
	await _let_the_alert_see()
	assert_false(alert.on_alert)
	assert_eq(_announcement().text, alert.all_clear_announcement, "the mothership announces the end of it")
	assert_true(await _wait_until_in_place(20.0), "the ships spread out")
	assert_true(absf(_length() - loose) < 25.0)
	assert_eq(_cells(), cells, "nobody changed place")

func test_a_fast_enemy_is_seen_from_further_away():
	var alert = world.fleet_alert
	var slow = _add_enemy("BaseEnemy", 2000.0)
	await _let_the_alert_see()
	assert_false(alert.on_alert)
	slow.free()
	_add_enemy("VultureEnemy", 2000.0)
	await _let_the_alert_see()
	assert_true(alert.on_alert)

func _ambush(delay: float) -> SectorEvent:
	var event = SectorEvent.new()
	event.after_step = 0
	event.delay = delay
	event.warp_in = true
	event.enemies = [load("res://ships/enemies/BaseEnemy.tscn")] as Array[PackedScene]
	return event

func test_the_fleet_is_ready_before_a_wave_shows_up():
	world.events = [_ambush(world.fleet_alert.warning_time + 30.0)] as Array[SectorEvent]
	world._on_objective_step_shown(0)
	await _let_the_alert_see()
	assert_false(world.fleet_alert.on_alert, "not that early")
	world.events = [_ambush(world.fleet_alert.warning_time - 1.0)] as Array[SectorEvent]
	world._on_objective_step_shown(0)
	await _let_the_alert_see()
	assert_true(world.fleet_alert.on_alert)
	assert_eq(world.enemies.get_child_count(), 0, "nobody is there yet")
	assert_true(await _wait_until_in_place(world.fleet_alert.warning_time - 1.5), "the fleet is ready")
	assert_eq(world.enemies.get_child_count(), 0, "before they show up")

func test_the_fleet_closes_ranks_before_an_evacuation_under_attack():
	var alert = world.fleet_alert
	# Without its opening animation
	world.wormhole.is_open = true
	world.evacuation.wave = _ambush(0.0)
	var start = world.evacuation.start_distance
	world.wormhole.global_position = world.mother_ship.global_position \
		+ world.route_heading * (start + world.mother_ship.speed * (alert.warning_time + 10.0))
	await _let_the_alert_see()
	assert_false(alert.on_alert, "not that early")
	world.wormhole.global_position = world.mother_ship.global_position \
		+ world.route_heading * (start + world.mother_ship.speed * (alert.warning_time - 1.0))
	await _let_the_alert_see()
	assert_true(alert.on_alert)
	assert_false(world.evacuation.is_active, "before it starts")

func test_the_fleet_closes_ranks_before_a_quiet_evacuation():
	var evacuation = world.evacuation
	# Without its opening animation
	world.wormhole.is_open = true
	evacuation.wave = null
	evacuation.horde = [] as Array[SectorEvent]
	var place_at = func(seconds: float):
		world.wormhole.global_position = world.mother_ship.global_position \
			+ world.route_heading * (evacuation.start_distance + world.mother_ship.speed * seconds)
	place_at.call(evacuation.close_ranks_time + 5.0)
	await _let_the_alert_see()
	assert_false(evacuation.is_closing_ranks, "not that early")
	place_at.call(evacuation.close_ranks_time - 0.5)
	await _let_the_alert_see()
	assert_true(evacuation.is_closing_ranks)
	assert_false(world.fleet_alert.on_alert, "no enemy is coming")
	assert_true(await _wait_until_in_place(evacuation.close_ranks_time - 1.5), "the fleet is ready")
	for ship in world.civilians():
		var place = world.fleet_formation.place_of(ship, world.route_heading, false)
		assert_true((ship.global_position - world.mother_ship.global_position).distance_to(place) < 25.0, "in tight formation")

func test_nobody_goes_back_in_formation_during_the_evacuation():
	world.evacuation._start()
	var ship = _upgrade(_in_the_middle(1), "TurretShip")
	await get_tree().physics_frame
	assert_false(ship.behavior.is_following())
	assert_true(ship.behavior.is_going_straight(), "it still goes straight on to the wormhole")

## Shot down rather than gone through: nothing enters the wormhole anymore, the sector would never end
func test_the_mothership_jumps_even_when_the_last_ship_is_destroyed():
	world.evacuation._start()
	for ship in world.civilians():
		ship.get_node("HealthSystem").on_hit(100000)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(world.civilians().is_empty())
	assert_true(world.evacuation._mothership_jumping)
