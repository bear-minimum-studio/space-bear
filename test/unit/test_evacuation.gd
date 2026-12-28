extends TestCase

## The fleet goes through the wormhole: straight on at its cruise speed, the mothership standing aside

var world: AbstractWorld
var center: Vector2
var heading: Vector2
var across: Vector2
## Speed of the fleet, before the mothership hurries
var cruise_speed: float

func before_each():
	FlockResources.reset()
	world = load("res://world/World2.tscn").instantiate()
	var flock = world.get_node("Flock")
	for i in 14:
		var ship = load("res://ships/civilians/civilian-ship/CivilianShip.tscn").instantiate()
		# As in the game, the ships are ready before the sector is
		add_child(ship)
		remove_child(ship)
		flock.add_child(ship)
	world.line_up_fleet()
	# Nobody to fight on the way
	var evacuation = world.get_node("Evacuation")
	evacuation.wave = null
	evacuation.horde = [] as Array[SectorEvent]
	add_child(world)
	for enemy in world.enemies.get_children():
		enemy.free()
	Engine.time_scale = 4.0
	heading = world.route_heading
	across = heading.orthogonal()
	# At cruise speed, and the wormhole detects the ships
	await _wait(3.0)
	world.wormhole.is_open = true
	world.wormhole.scale = Vector2.ONE
	world.wormhole.monitoring = true
	center = world.mother_ship.global_position + heading * (evacuation.start_distance - 10.0)
	world.wormhole.global_position = center
	cruise_speed = world.mother_ship.speed
	world.evacuation._start()

func after_each():
	Engine.time_scale = 1.0
	world.free()
	WorldReference.current_world = null
	FlockResources.reset()

func _wait(seconds: float):
	for i in int(seconds * Engine.physics_ticks_per_second / Engine.time_scale):
		await get_tree().physics_frame

func test_the_ships_go_straight_at_cruise_speed_until_the_wormhole():
	var lanes = {}
	for ship in world.civilians():
		lanes[ship] = (ship.global_position - center).dot(across)
	var frames = 0
	while not world.civilians().is_empty() and frames < 2000:
		frames += 1
		await get_tree().physics_frame
		for ship in lanes.keys():
			if ship.process_mode == Node.PROCESS_MODE_DISABLED:
				# Sucked in from its edge, or when level with it
				lanes.erase(ship)
				continue
			assert_almost_eq((ship.global_position - center).dot(across), lanes[ship], 6.0, "it stays on its line")
			assert_almost_eq(ship.velocity.length(), cruise_speed, 3.0, "at the pace of the fleet")
		if not _failures.is_empty():
			return
	assert_true(world.civilians().is_empty(), "everyone is through")

func test_the_mothership_waits_next_to_the_wormhole_across_the_route_then_rushes_in():
	var mother_ship = world.mother_ship
	assert_not_null(mother_ship.get_node_or_null("UI/SpeechBubble"), "it says so")
	# Not faster than the real game: the time step changes how the ships brake
	Engine.time_scale = 1.0
	await _wait(8.0)
	var place = mother_ship.global_position
	assert_almost_eq((center - place).dot(heading), world.evacuation.guard_distance, 10.0, "just before the wormhole")
	# It stops there, instead of going round and round
	for i in 120:
		await get_tree().physics_frame
		assert_true(mother_ship.global_position.distance_to(place) < 2.0, "it stays there")
		assert_true(absf(Vector2.from_angle(mother_ship.rotation).dot(heading)) < 0.05, "across the route")
		if not _failures.is_empty():
			return
	for ship in world.civilians():
		var gap = absf((ship.global_position - mother_ship.global_position).dot(across))
		assert_true(gap > world.evacuation.guard_margin - 10.0, "out of the way: %d" % gap)
	for ship in world.civilians():
		ship.get_node("HealthSystem").on_hit(100000)
	# On its way: it is through 2 s later
	await _wait(1.0)
	assert_almost_eq(mother_ship.velocity.length(), cruise_speed * world.evacuation.speed_boost, 2.0, "full throttle")
	assert_true(mother_ship.velocity.normalized().dot((center - mother_ship.global_position).normalized()) > 0.99, "to the wormhole")
	await _wait(15.0)
	assert_false(mother_ship.visible, "it is through")

func test_a_ship_far_off_its_line_still_goes_through():
	var ship = world.civilians()[0]
	ship.global_position = center + across * 900.0 + heading * 50.0
	ship.behavior.go_straight(heading, cruise_speed)
	await _wait(1.0)
	assert_eq(ship.behavior.target_position, center)
	await _wait(35.0)
	assert_true(ship.is_in_group(Groups.JUMPED))

func test_the_pilot_aims_at_the_center_then_dives_straight_into_it():
	Engine.time_scale = 1.0
	var player = world.player
	var start = center + Vector2(-120.0, 60.0)
	var aim = (center - start).angle()
	# Facing almost away from it
	player.start_scripted_flight()
	player.global_position = start
	player.rotation = aim + 2.5
	await _wait(0.1)
	var jumped = [false]
	var on_jumped = func(): jumped[0] = true
	Events.convoy_reached_wormhole.connect(on_jumped)
	world.evacuation._swallow_pilot()
	var turned = 0.0
	var last_rotation = player.rotation
	for i in 180:
		await get_tree().physics_frame
		turned += absf(angle_difference(last_rotation, player.rotation))
		last_rotation = player.rotation
		if player.global_position.distance_to(start) > 2.0:
			assert_almost_eq(angle_difference(player.rotation, aim), 0.0, 0.02, "it aims at the center before it moves")
		if jumped[0] or not _failures.is_empty():
			break
	Events.convoy_reached_wormhole.disconnect(on_jumped)
	assert_true(jumped[0], "the sector ends")
	assert_almost_eq(turned, 2.5, 0.05, "the shortest way, no full turn")
	assert_true(player.global_position.distance_to(center) < 1.0, "in the middle of the wormhole")

func _enemies() -> Array:
	return get_tree().get_nodes_in_group(Groups.ENEMY)

func _attack_with(count: int):
	var wave = SectorEvent.new()
	for i in count:
		wave.enemies.append(load("res://ships/enemies/base-enemy/BaseEnemy.tscn"))
	world.evacuation.wave = wave

## Killing everybody gives no peace to go and get the ships to save
func test_the_enemies_keep_coming_more_and_more_until_the_pilot_jumps():
	var evacuation = world.evacuation
	_attack_with(2)
	world.player.health_system.invulnerable = true
	for expected in [2, 3, 4]:
		evacuation._reinforcements_timer = 0.1
		await _wait(1.0)
		assert_eq(_enemies().size(), expected)
		for enemy in _enemies():
			enemy.free()
	evacuation._reinforcements_timer = 0.1
	evacuation._pilot_jumping = true
	await _wait(1.0)
	assert_eq(_enemies().size(), 0, "the pilot is gone")

func test_the_reinforcements_wait_while_there_are_too_many_enemies():
	_attack_with(2)
	world.evacuation.max_enemies = 2
	for i in 3:
		world.evacuation._reinforcements_timer = 0.1
		await _wait(1.0)
		assert_eq(_enemies().size(), 2)

func test_no_reinforcements_in_a_quiet_sector():
	world.evacuation._reinforcements_timer = 0.1
	await _wait(1.0)
	assert_eq(_enemies().size(), 0)

func test_the_enemies_chase_the_pilot_once_the_fleet_is_through():
	_attack_with(2)
	world.player.freeze = true
	world.player.global_position = center - heading * 1500.0
	world.player.health_system.invulnerable = true
	world.mother_ship.global_position = center
	world.evacuation._on_mothership_through()
	world.evacuation._reinforcements_timer = 0.1
	await _wait(1.0)
	assert_eq(_enemies().size(), 2)
	for ship in world.civilians():
		ship.leave_fleet()
	await _wait(0.5)
	for enemy in _enemies():
		assert_eq(enemy.behavior.target, world.player, "not the mothership, gone")
		assert_true(enemy.global_position.distance_to(world.player.global_position) < 2000.0, "they come at the pilot")
	world.mother_ship.unpark()
	assert_true(world.mother_ship.is_in_group(Groups.ALLY), "back in the next sector")
