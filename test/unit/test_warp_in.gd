extends TestCase

## Enemies jumping in through small wormholes, in the middle of the fleet's way

var world: AbstractWorld

func before_each():
	FlockResources.reset()
	world = load("res://world/World2.tscn").instantiate()
	var flock = world.get_node("Flock")
	for i in 22:
		var ship = load("res://ships/civilians/CivilianShip.tscn").instantiate()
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
		event.enemies.append(load("res://ships/enemies/BaseEnemy.tscn"))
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
