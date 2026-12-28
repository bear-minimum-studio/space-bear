extends TestCase

## The sectors made at random

const SEEDS = 40
const DIFFICULTIES = [1, 3, 6]

func after_each():
	get_tree().paused = false
	Engine.time_scale = 1.0
	WorldReference.current_world = null
	FlockResources.reset()

func _recipes() -> Array[SectorRecipe]:
	var world = load("res://world/generator/GeneratedWorld.tscn").instantiate()
	var recipes = world.recipes
	assert_null(world.plan, "the scene to inherit generates nothing")
	world.free()
	return recipes

func _for_each_plan(check: Callable):
	for recipe in _recipes():
		for difficulty in DIFFICULTIES:
			for i in SEEDS:
				check.call(SectorGenerator.plan(recipe, difficulty, i + 1))

## Everything in the plan, to compare two of them
func _content(plan: SectorPlan) -> String:
	var event_content = func(event): return [event.at_progress, event.direction, event.message, event.warp_in,
		event.drifting_asteroids, event.enemies.map(func(enemy): return enemy.resource_path)]
	return str([str(plan), plan.route, plan.intro, plan.tint, plan.background_place, plan.asteroids,
		plan.patrols.map(func(patrol): return [patrol.option.resource_path, patrol.position]),
		plan.events.map(event_content),
		event_content.call(plan.evacuation_wave) if plan.evacuation_wave != null else null,
		plan.stranded.map(func(ship): return [ship.scene.resource_path, ship.position, ship.rotation]),
		plan.castaway_group.resource_path if plan.castaway_group != null else "", plan.castaways_place,
		plan.castaways.map(func(ship): return [ship.scene.resource_path, ship.position, ship.rotation])])

func test_a_seed_always_gives_the_same_sector():
	for recipe in _recipes():
		var first = _content(SectorGenerator.plan(recipe, 3, 42))
		randi()
		assert_eq(_content(SectorGenerator.plan(recipe, 3, 42)), first, recipe.title)
		assert_ne(_content(SectorGenerator.plan(recipe, 3, 43)), first, recipe.title)

func test_the_enemies_are_worth_the_threat_of_the_difficulty():
	_for_each_plan(func(plan):
		var budget = SectorGenerator.threat_for(plan.recipe, plan.difficulty)
		assert_true(plan.threat <= budget + 0.01, "%s: over the budget, %.1f" % [plan, budget])
		assert_true(plan.enemy_count() > 0, "%s: nobody" % plan))
	for recipe in _recipes():
		var average = func(difficulty): return range(1, SEEDS + 1).reduce(func(total, i):
			return total + SectorGenerator.plan(recipe, difficulty, i).threat, 0.0) / SEEDS
		assert_true(average.call(1) < average.call(3) and average.call(3) < average.call(6), "%s: harder and harder" % recipe.title)

func test_enemies_wait_for_their_difficulty():
	_for_each_plan(func(plan):
		for patrol in plan.patrols:
			assert_true(patrol.option.min_difficulty <= plan.difficulty, str(plan)))

## The shields and the healers never come alone, and only late
func test_the_supports_come_with_enemies_that_fight():
	var supports = [preload("res://ships/enemies/shield-enemy/ShieldEnemy.tscn"), preload("res://ships/enemies/healing-enemy/HealingEnemy.tscn")]
	var seen = {"count": 0}
	_for_each_plan(func(plan):
		var groups = plan.events.map(func(event): return event.enemies)
		groups.append(plan.patrols.map(func(patrol): return patrol.option.scene))
		if plan.evacuation_wave != null:
			groups.append(plan.evacuation_wave.enemies)
		for enemies in groups:
			var count = enemies.filter(func(enemy): return enemy in supports).size()
			seen.count += count
			assert_true(count == 0 or plan.difficulty >= 5, "%s: too early" % plan)
			assert_true(count * 2 <= enemies.size() - count, "%s: %d supports among %d" % [plan, count, enemies.size()]))
	assert_true(seen.count > 0, "there are some")

func test_everything_has_room():
	_for_each_plan(func(plan):
		for i in plan.asteroids.size():
			var place = plan.asteroids[i]
			assert_true(place.length() >= SectorGenerator.START_CLEARANCE, "%s: asteroid on the fleet" % plan)
			assert_true(place.distance_to(plan.route) >= SectorGenerator.WORMHOLE_CLEARANCE, "%s: asteroid on the wormhole" % plan)
			for j in i:
				assert_true(place.distance_to(plan.asteroids[j]) >= SectorGenerator.ASTEROID_SPACING, "%s: asteroids on each other" % plan)
		for patrol in plan.patrols:
			assert_true(patrol.position.length() >= SectorGenerator.PATROL_MIN_DISTANCE - 1.0, "%s: enemy on the fleet" % plan))

func test_the_events_come_one_after_the_other():
	_for_each_plan(func(plan):
		var last = 0.0
		for event in plan.events:
			assert_true(event.at_progress > last and event.at_progress < 1.0, "%s: events %s" % [plan, plan.events.map(func(e): return e.at_progress)])
			assert_ne(event.message, "", str(plan))
			last = event.at_progress)

func test_the_sector_is_built_as_planned():
	for recipe in _recipes():
		var plan = SectorGenerator.plan(recipe, 3, 7)
		var world = GeneratedWorld.from_plan(plan)
		assert_eq(world.get_node("Asteroids").get_child_count(), plan.asteroids.size(), recipe.title)
		assert_eq(world.get_node("Enemies").get_child_count(), plan.patrols.size(), recipe.title)
		var route = world.get_node("Wormhole").position - world.get_node("Flock/MotherShip").position
		assert_true(route.is_equal_approx(plan.route), recipe.title)
		assert_eq(world.has_node("Regroup"), not plan.stranded.is_empty(), recipe.title)
		world.free()

## Now and then, around a planet or adrift, and introduced by their dialogue
func test_some_sectors_have_castaways():
	var groups = {}
	var counts = {"with": 0, "all": 0}
	_for_each_plan(func(plan):
		if plan.recipe.stranded_ships != Vector2i.ZERO:
			assert_null(plan.castaway_group, "%s: already a rescue" % plan)
			return
		counts.all += 1
		assert_eq(plan.castaway_group != null, not plan.castaways.is_empty(), str(plan))
		if plan.castaway_group != null:
			counts.with += 1
			groups[plan.castaway_group.resource_path] = plan)
	var share = counts.with / float(counts.all)
	assert_true(share > 0.15 and share < 0.45, "%d%% of them" % (share * 100.0))
	assert_eq(groups.size(), 2, "a planet, or adrift")
	for plan in groups.values():
		var world = GeneratedWorld.from_plan(plan)
		add_child(world)
		var castaways: Castaways = world.get_node("Castaways")
		assert_eq(castaways.stranded().size(), plan.castaways.size())
		assert_ne(castaways.intro(), "")
		world.free()

func test_the_evacuation_starts_where_the_generator_thinks():
	var world = load("res://world/generator/GeneratedWorld.tscn").instantiate()
	assert_eq(world.get_node("Evacuation").start_distance, SectorGenerator.EVACUATION_DISTANCE)
	world.free()

func test_random_sectors_are_never_twice_the_same_kind_in_a_row():
	var last = null
	for i in 10:
		var world = load("res://world/generator/RandomSector1.tscn").instantiate()
		assert_ne(world.plan.recipe, last)
		last = world.plan.recipe
		world.free()

## The fleet travels from one generated sector to the next, like between the others
func test_the_fleet_goes_from_a_random_sector_to_the_next():
	var game = load("res://test/sectors/Sector4.tscn").instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	game.worlds[3] = load("res://world/generator/RandomSector1.tscn")
	game.planned_sectors[4] = SectorGenerator.plan(_recipes()[0], 3, 5)
	add_child(game)
	await Events.game_ready
	assert_true(game.world is GeneratedWorld)
	var ships = game.world.civilians().size()
	await game._level_change()
	assert_true(game.world is GeneratedWorld)
	assert_eq(game.world.plan, game.planned_sectors[4], "a planned sector replaces the scene")
	assert_eq(game.world.civilians().size(), ships)
	for ship in game.world.civilians():
		var from_mothership = ship.global_position - game.world.mother_ship.global_position
		assert_true(from_mothership.dot(game.world.route_heading) < 0.0, "behind the mothership")
	game.free()

## For the fleets full of upgrades: not only more enemies, stronger ones, and after the civilians
func test_the_late_sectors_have_elite_enemies():
	assert_eq(SectorGenerator.strength_for(SectorGenerator.ELITE_DIFFICULTY), 1.0)
	var normal = load("res://ships/enemies/base-enemy/BaseEnemy.tscn").instantiate()
	for recipe in _recipes():
		for i in 10:
			var plan = SectorGenerator.plan(recipe, 8, i + 1)
			for event in plan.events:
				assert_true(event.enemies.is_empty() or event.warp_in or event.direction != SectorEvent.Direction.AHEAD, str(plan))
			for patrol in plan.patrols:
				assert_true(absf(patrol.position.angle_to(-plan.route)) < PI * 0.75, "%s: a patrol ahead" % plan)
	var world = GeneratedWorld.from_plan(SectorGenerator.plan(load("res://world/generator/recipes/EnemyPatrols.tres"), 8, 1))
	assert_eq(world.enemy_strength, SectorGenerator.strength_for(8))
	var elite = Helpers.find_in_array(world.get_node("Enemies").get_children(), func(enemy):
		return enemy.scene_file_path == normal.scene_file_path)
	assert_true(elite.get_node("HealthSystem").max_health > normal.get_node("HealthSystem").max_health)
	assert_true(elite.get_node("Turrets").get_child(0).shots_per_second > normal.get_node("Turrets").get_child(0).shots_per_second)
	assert_true(elite.kill_bonus < normal.kill_bonus)
	normal.free()
	world.free()
