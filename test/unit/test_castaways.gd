extends TestCase

## The ships to save on the way, off the route: hidden from the enemies until the pilot goes and gets them

## Around the castaways, no enemy shows up closer than that
const ENEMY_CLEARANCE = 850.0
## They are a detour, out of the screen when following the fleet
const ROUTE_CLEARANCE = 1000.0

var world: AbstractWorld
var castaways: Castaways

func after_each():
	Engine.time_scale = 1.0
	if world != null:
		world.free()
	world = null
	WorldReference.current_world = null
	FlockResources.reset()

func _start(path := "res://world/World3.tscn"):
	world = load(path).instantiate()
	# Nobody else around, and nothing else to come
	for enemy in world.get_node("Enemies").get_children():
		enemy.free()
	world.events = [] as Array[SectorEvent]
	var evacuation = world.get_node("Evacuation")
	evacuation.wave = null
	evacuation.horde = [] as Array[SectorEvent]
	add_child(world)
	world.started = true
	castaways = world.get_node("Castaways")
	# Far from everyone
	world.player.freeze = true
	world.player.global_position = Vector2(-5000, 5000)

func _physics_frames(count: int):
	for i in count:
		await get_tree().physics_frame

func _worlds_with_castaways() -> Array:
	var game = load("res://game/Game.tscn").instantiate()
	var paths = game.worlds.map(func(scene): return scene.resource_path)
	game.free()
	return paths.filter(func(path):
		var sector = load(path).instantiate()
		var found = sector.has_node("Castaways")
		sector.free()
		return found)

## Now and then, not in every sector
func test_some_sectors_have_castaways_and_some_circle_a_planet():
	var paths = _worlds_with_castaways()
	assert_true(paths.size() >= 2 and paths.size() <= 3)
	var planets = 0
	for path in paths:
		var sector = load(path).instantiate()
		if sector.has_node("Castaways/DeadPlanet"):
			planets += 1
			assert_ne(sector.get_node("Castaways").orbit_speed, 0.0, path)
		sector.free()
	assert_true(planets >= 1 and planets < paths.size(), "only some of them")

func test_the_enemies_never_show_up_near_the_castaways():
	for path in _worlds_with_castaways():
		_check_clearance(load(path).instantiate(), path.get_file())

## The sectors made at random too
func test_the_enemies_never_show_up_near_the_castaways_of_a_random_sector():
	var checked = {}
	for recipe in ["AsteroidField", "EnemyPatrols", "MeteorStorm", "Ambush"]:
		for i in 30:
			var plan = SectorGenerator.plan(load("res://world/generator/recipes/%s.tres" % recipe), [1, 3, 6][i % 3], i + 1)
			if plan.castaway_group != null and checked.get(recipe, 0) < 3:
				checked[recipe] = checked.get(recipe, 0) + 1
				_check_clearance(GeneratedWorld.from_plan(plan), str(plan))
	assert_eq(checked.size(), 4, "every kind of sector may have some: %s" % checked)

## Otherwise the pilot can go and get them in peace once the fleet is through
func test_the_fleet_is_attacked_at_the_end_of_every_sector_with_castaways():
	var attacks = {}
	for path in _worlds_with_castaways():
		var sector = load(path).instantiate()
		attacks[path] = sector.get_node("Evacuation").wave
		sector.free()
	for recipe in ["AsteroidField", "EnemyPatrols", "MeteorStorm", "Ambush"]:
		for i in 60:
			var plan = SectorGenerator.plan(load("res://world/generator/recipes/%s.tres" % recipe), i % 6 + 1, i + 1)
			if plan.castaway_group != null:
				attacks[str(plan)] = plan.evacuation_wave
	for sector in attacks:
		assert_true(attacks[sector] != null and not attacks[sector].enemies.is_empty(), sector)

func _check_clearance(sector: AbstractWorld, file: String):
	world = sector
	add_child(world)
	var site: Vector2 = world.get_node("Castaways").global_position
	var start: Vector2 = world.mother_ship.global_position
	var heading = world.route_heading
	assert_true(absf((site - start).dot(heading.orthogonal())) >= ROUTE_CLEARANCE, "%s: too close to the route" % file)
	var places = {}
	for enemy in world.enemies.get_children():
		places[enemy.name] = enemy.global_position
	var speed: float = world.mother_ship.speed
	for event in world.events:
		var travelled = event.delay * speed if event.after_step >= 0 \
			else event.at_progress * (world.initial_distance_to_wormhole - world.wormhole.get_collision_size())
		_add_wave(places, event, start + heading * travelled)
	if world.has_wormhole_ahead():
		var last_stand = world.wormhole.global_position - heading * world.evacuation.start_distance
		for event in [world.evacuation.wave] + world.evacuation.horde:
			_add_wave(places, event, last_stand)
	for place in places:
		var distance = places[place].distance_to(site)
		assert_true(distance >= ENEMY_CLEARANCE, "%s: %s shows up %d away" % [file, place, distance])
	world.free()
	world = null

## The ones jumping in come out on screen, around the pilot: their place is not known in advance
func _add_wave(places: Dictionary, event: SectorEvent, mother_ship: Vector2):
	if event != null and not event.enemies.is_empty() and not event.warp_in:
		places["wave %d" % places.size()] = mother_ship + world.event_spawner._event_direction(event) * event.distance

func test_the_enemies_ignore_the_castaways():
	_start()
	var ship = castaways.stranded()[0]
	var enemy = load("res://ships/enemies/base-enemy/BaseEnemy.tscn").instantiate()
	world.enemies.add_child(enemy)
	enemy.global_position = ship.global_position + Vector2(150, 0)
	await _physics_frames(10)
	assert_ne(enemy.behavior.target, ship, "it chases the fleet, even far away")
	assert_not_null(enemy.behavior.target)
	assert_eq(ship.collision_layer, 0, "and nothing hits the castaways by accident")
	castaways.rescue(ship)
	assert_ne(ship.collision_layer, 0, "until they join the fleet")

func test_a_stray_bullet_goes_through_them():
	_start()
	var ship = castaways.stranded()[0]
	for target in [ship, world.civilians()[0] if not world.civilians().is_empty() else world.mother_ship]:
		var shape = PhysicsPointQueryParameters2D.new()
		await _physics_frames(2)
		shape.position = target.global_position
		shape.collision_mask = 9
		var hits = world.get_world_2d().direct_space_state.intersect_point(shape)
		assert_eq(hits.any(func(hit): return hit.collider == target), target != ship, target.name)

func test_they_circle_around_their_planet():
	_start()
	var ships = castaways.stranded()
	var center = castaways.global_position
	var before = ships.map(func(ship): return ship.global_position - center)
	await _physics_frames(60 * 10)
	for i in ships.size():
		var now = ships[i].global_position - center
		assert_almost_eq(now.length(), before[i].length(), 15.0, "it stays on its orbit")
		# 10 s at that speed, less a little to get going
		var turned = before[i].angle_to(now) * before[i].length()
		assert_true(turned > 300.0 and turned < 420.0, "it flew %d along its orbit" % turned)

func test_the_pilot_brings_them_back_to_the_moving_fleet():
	_start()
	var ships = castaways.stranded()
	for ship in ships:
		world.player.global_position = ship.global_position
		await _physics_frames(2)
		assert_true(ship.is_in_group(Groups.FLOCK))
		assert_eq(ship.get_parent(), world.flock)
		assert_false(ship.is_in_group(Groups.STRANDED))
	Engine.time_scale = 4.0
	# Even the ones that were ahead of it: they don't wait for the fleet to come
	for i in 60 * 20:
		await get_tree().physics_frame
		if ships.all(func(ship): return ship.behavior.is_in_place()) or world.evacuation.is_active:
			break
	assert_true(ships.all(func(ship): return ship.behavior.is_in_place()), "in formation 20 s later")

func test_a_ship_brought_back_during_the_evacuation_goes_through_too():
	_start()
	var mother_ship = world.mother_ship
	mother_ship.global_position = world.wormhole.global_position - world.route_heading * (world.evacuation.start_distance - 50.0)
	world.wormhole.is_open = true
	world.wormhole.scale = Vector2.ONE
	world.wormhole.monitoring = true
	# Somebody left to wait for
	var ships = castaways.stranded()
	castaways.rescue(ships[0])
	await _physics_frames(2)
	assert_true(world.evacuation.is_active)
	castaways.rescue(ships[1])
	Engine.time_scale = 4.0
	for i in 60 * 40:
		await get_tree().physics_frame
		if ships[1].is_in_group(Groups.JUMPED):
			break
		assert_true(ships[1].velocity.length() < 46.0, "no faster than the other ships: %d" % ships[1].velocity.length())
		if not _failures.is_empty():
			return
	assert_true(ships[1].is_in_group(Groups.JUMPED), "it is through")
	world.restore_jumped_ships()
	assert_eq(ships[1].speed, 45.0, "back to its normal speed")

func test_a_ship_the_pilot_did_not_wait_for_is_ready_for_the_next_sector():
	_start()
	var ship = castaways.stranded()[0]
	castaways.rescue(ship)
	ship.boost_speed(5.0)
	ship.take_out_of_play()
	world.restore_jumped_ships()
	assert_eq(ship.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_true(ship.is_in_group(Groups.FLOCK))
	assert_eq(ship.speed, 45.0)

## The meteors would go through them, but it would look like a crash: their way passes beside them
func test_the_meteor_showers_pass_beside_the_ships_waiting_for_the_pilot():
	var showers = 0
	var sectors = _worlds_with_castaways()
	var plan = Helpers.find_in_array(range(1, 200).map(func(i):
		return SectorGenerator.plan(load("res://world/generator/recipes/MeteorStorm.tres"), 1, i)),
		func(candidate): return candidate.castaway_group != null)
	for sector in sectors.map(func(path): return load(path).instantiate()) + [GeneratedWorld.from_plan(plan)]:
		world = sector
		add_child(world)
		var stranded = get_tree().get_nodes_in_group(Groups.STRANDED)
		assert_false(stranded.is_empty(), world.name)
		for event in world.events.filter(func(e): return e.drifting_asteroids > 0):
			showers += 1
			world.event_spawner._spawn_drifting_asteroids(event)
		for rock in get_tree().get_nodes_in_group(Groups.DRIFTING_ASTEROIDS):
			for ship in stranded:
				# Wherever it is on its orbit
				var holder: StrandedShips = ship.get_parent()
				var orbits = holder is Castaways and holder.orbit_speed != 0.0
				var center = holder.global_position if orbits else ship.global_position
				var reach = ship.position.length() if orbits else 0.0
				var aside = absf((center - rock.global_position).cross(rock.linear_velocity.normalized()))
				assert_true(aside >= reach + 125.0, "%s: a meteor passes %d from %s" % [world.scene_file_path, aside - reach, ship.name])
		world.free()
	world = null
	assert_true(showers >= 4, "%d showers" % showers)

func test_the_meteors_do_not_avoid_the_ships_already_brought_back():
	_start()
	var place = castaways.global_position + Vector2(0, -1500)
	assert_ne(world.event_spawner._past_stranded_ships(place, Vector2.UP), place)
	for ship in castaways.stranded():
		castaways.rescue(ship)
	assert_eq(world.event_spawner._past_stranded_ships(place, Vector2.UP), place)
