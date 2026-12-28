extends TestCase

## Enemies jumping in through small wormholes, in the middle of the fleet's way

var world: AbstractWorld

func before_each():
	FlockResources.reset()
	world = load("res://world/World2.tscn").instantiate()
	var flock = world.get_node("Flock")
	for i in 22:
		var ship = load("res://ships/civilians/civilian-ship/CivilianShip.tscn").instantiate()
		add_child(ship)
		remove_child(ship)
		flock.add_child(ship)
	world.line_up_fleet()
	add_child(world)
	for enemy in world.enemies.get_children():
		enemy.free()
	await get_tree().physics_frame

func after_each():
	Engine.time_scale = 1.0
	world.free()
	WorldReference.current_world = null
	FlockResources.reset()

func _fleet() -> Array:
	return [world.mother_ship] + world.civilians()

func _jump_in(event: SectorEvent) -> Array:
	world.event_spawner.trigger(event)
	Engine.time_scale = 4.0
	await get_tree().create_timer(event.enemies.size() * SectorEventSpawner.WARP_IN_STAGGER + 2.1, false).timeout
	return world.enemies.get_children()

## Wherever the pilot is, so wherever the screen is
func test_enemies_never_jump_in_among_the_fleet():
	var event = SectorEvent.new()
	event.warp_in = true
	for i in 4:
		event.enemies.append(load("res://ships/enemies/base-enemy/BaseEnemy.tscn"))
	var last = world.civilians()[-1].global_position
	for offset in [Vector2.ZERO, Vector2(1500, 0), Vector2(-1500, 0), Vector2(0, 1000), Vector2(0, -1000), Vector2(2400, 1300)]:
		world.player.global_position = last + offset
		world.camera.reset_smoothing()
		world.camera.force_update_scroll()
		var enemies = await _jump_in(event)
		assert_eq(enemies.size(), 4)
		for enemy in enemies:
			assert_eq(enemy.process_mode, Node.PROCESS_MODE_INHERIT, "it is out")
			var nearest = Helpers.find_nearest_node(enemy, _fleet())
			var distance = enemy.global_position.distance_to(nearest.global_position)
			assert_true(distance > 0.85 * enemy.behavior.distance_to_target,
				"pilot at %s: an enemy came out at %d from the fleet" % [offset, distance])
			enemy.free()

func test_an_enemy_jumps_in_on_its_side_when_the_fleet_is_not_there():
	world.player.global_position = world.mother_ship.global_position + Vector2(20000, 0)
	world.camera.force_update_scroll()
	var origin = world.event_spawner._warp_in_origin(0.0, 370.0)
	var center = world.camera.get_screen_center_position()
	assert_almost_eq((origin - center).angle(), 0.0, 0.01)

func _is_on_screen(node: Node2D) -> bool:
	var from_center = (node.global_position - world.camera.get_screen_center_position()).abs()
	var half_size = world.get_viewport_rect().size / world.camera.zoom / 2.0
	return from_center.x < half_size.x and from_center.y < half_size.y

func _swarm(direction: SectorEvent.Direction) -> SectorEvent:
	var event = SectorEvent.new()
	event.direction = direction
	event.distance = 1100.0
	event.spacing = 80.0
	for i in 5:
		event.enemies.append(load("res://ships/enemies/swarm-enemy/SwarmEnemy.tscn"))
	return event

## Even when the mothership, that the distance is counted from, is far from the screen or from its fleet
func test_enemies_flying_in_never_appear_on_screen_nor_on_the_fleet():
	var mother_ship = world.mother_ship
	for direction in SectorEvent.Direction.values():
		for side in [-1.0, 1.0]:
			for watched in [mother_ship, world.civilians()[-1]]:
				var start = mother_ship.global_position
				mother_ship.global_position += world.route_heading.rotated(PI / 3.0 * side) * 600.0
				world.player.global_position = watched.global_position + world.route_heading.orthogonal() * side * 500.0
				world.camera.reset_smoothing()
				world.camera.force_update_scroll()
				world.event_spawner.trigger(_swarm(direction))
				var enemies = world.enemies.get_children()
				assert_eq(enemies.size(), 5)
				for enemy in enemies:
					assert_false(_is_on_screen(enemy), "from %d, on side %d" % [direction, side])
					var nearest = Helpers.find_nearest_node(enemy, _fleet())
					assert_true(enemy.global_position.distance_to(nearest.global_position) >= SectorEventSpawner.SPAWN_FLEET_DISTANCE)
					enemy.free()
				mother_ship.global_position = start

func test_enemies_jump_in_when_there_is_no_room_before_the_wormhole():
	world._rift_appeared = true
	world.wormhole.global_position = world.mother_ship.global_position + world.route_heading * 640.0
	var event = _swarm(SectorEvent.Direction.AHEAD)
	assert_true(world.event_spawner._places_out_of_sight(event, world.route_heading).is_empty())
	# There is some on the sides, and behind
	for direction in [SectorEvent.Direction.LEFT, SectorEvent.Direction.RIGHT, SectorEvent.Direction.BEHIND]:
		var heading = world.event_spawner._event_direction(_swarm(direction))
		assert_eq(world.event_spawner._places_out_of_sight(_swarm(direction), heading).size(), 5, "from %d" % direction)
	assert_eq((await _jump_in(event)).size(), 5)
