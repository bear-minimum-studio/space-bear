extends TestCase

const ASTEROID_SCENE = preload("res://world/asteroids/Asteroid.tscn")

var _world: Node2D
var _previous_world
var _bonus_world: AbstractWorld

func before_each():
	FlockResources.reset()
	_world = Node2D.new()
	add_child(_world)
	# Only receives the bonus labels: kept out of the tree, so it needs no sector content
	_previous_world = WorldReference.current_world
	_bonus_world = AbstractWorld.new()
	WorldReference.current_world = _bonus_world

func after_each():
	WorldReference.current_world = _previous_world
	_bonus_world.free()
	_world.free()
	FlockResources.reset()

## The rocks of a shower are small: less health, less ore, lighter impacts
func test_a_small_asteroid_is_weaker_and_worth_less():
	var big = ASTEROID_SCENE.instantiate()
	var small = ASTEROID_SCENE.instantiate()
	small.resize(0.5)
	_world.add_child(big)
	_world.add_child(small)
	assert_true(small.get_node("HealthSystem").max_health < big.get_node("HealthSystem").max_health)
	assert_true(small.kill_bonus < big.kill_bonus)
	assert_true(small.impact_damage < big.impact_damage)
	assert_true(small.get_node("CollisionShape2D").shape.radius < big.get_node("CollisionShape2D").shape.radius)
	assert_ne(small.get_node("CollisionShape2D").shape, big.get_node("CollisionShape2D").shape, "the big one keeps its own hitbox")

## A drifting rock breaks apart for good once destroyed, a still one stays as an empty rock
func test_a_drifting_asteroid_breaks_apart():
	var asteroid = ASTEROID_SCENE.instantiate()
	_world.add_child(asteroid)
	asteroid.drift(Vector2.RIGHT * 50.0)
	assert_true(asteroid.is_in_group("drifting-asteroids"))
	HealthSystem.hit_health_system(asteroid, 100000)
	assert_false(asteroid.is_in_group("drifting-asteroids"))
	assert_false(asteroid.get_node("SpriteContainer").visible, "nothing left of the rock")
	assert_eq(FlockResources.get_resources(), FlockResources.initial_resources + asteroid.kill_bonus)
	await get_tree().create_timer(2.2).timeout
	assert_false(is_instance_valid(asteroid), "gone once its ore burst out")

func test_ally_turrets_shoot_drifting_asteroids():
	var turret = load("res://weapons/turrets/bullet-turrets/AutoBulletTurret.tscn").instantiate()
	var behavior = turret.get_node("AutoTurretBehavior")
	# Out of the tree: the behavior's turret is not set yet
	behavior.turret = turret
	var still = ASTEROID_SCENE.instantiate()
	var drifting = ASTEROID_SCENE.instantiate()
	_world.add_child(still)
	_world.add_child(drifting)
	drifting.drift(Vector2.RIGHT)
	turret.turret_allegiance = AbstractTurret.Allegiance.ALLY
	assert_true(behavior._is_target(drifting))
	assert_false(behavior._is_target(still), "a still asteroid is left to the pilot")
	turret.turret_allegiance = AbstractTurret.Allegiance.ENEMY
	assert_false(behavior._is_target(drifting), "enemies don't care")
	turret.free()

func _shield(health: int) -> Shield:
	var shield: Shield = load("res://shared/shield/Shield.tscn").instantiate()
	shield.max_health = health
	_world.add_child(shield)
	return shield

## It crashes into the shield, which protects the ship inside but takes a lot more damage than the hull would
func test_a_drifting_asteroid_crashes_into_a_shield():
	var shield = _shield(200)
	var ship = load("res://ships/civilians/CivilianShip.tscn").instantiate()
	_world.add_child(ship)
	var ship_health = ship.get_node("HealthSystem")
	var asteroid = ASTEROID_SCENE.instantiate()
	asteroid.position = Vector2(400, 0)
	_world.add_child(asteroid)
	asteroid.drift(Vector2.LEFT * 170.0)
	for i in 60 * 4:
		await get_tree().physics_frame
		if not asteroid.has_resources:
			break
	assert_false(asteroid.has_resources, "it shattered")
	assert_true(asteroid.position.x > shield.shield_size, "on the edge of the shield")
	assert_eq(200 - shield.health_system.health, roundi(asteroid.impact_damage * asteroid.shield_damage_factor))
	assert_true(shield.health_system.max_health - shield.health_system.health > asteroid.impact_damage * 2)
	assert_true(ship_health.is_full_hp(), "the ship is safe")

## A broken shield stops nothing
func test_a_drifting_asteroid_goes_through_a_broken_shield():
	var shield = _shield(10)
	HealthSystem.hit_health_system(shield, 10)
	var asteroid = ASTEROID_SCENE.instantiate()
	asteroid.position = Vector2(200, 0)
	_world.add_child(asteroid)
	asteroid.drift(Vector2.LEFT * 170.0)
	for i in 60 * 2:
		await get_tree().physics_frame
	assert_true(asteroid.has_resources)
	assert_true(asteroid.position.x < 0.0)

## The rocks of a shower must live long enough to reach the fleet, from as far as they come
func test_a_shower_does_not_vanish_on_its_way():
	var asteroid = ASTEROID_SCENE.instantiate()
	_world.add_child(asteroid)
	var game = load("res://game/Game.tscn").instantiate()
	for scene in game.worlds:
		var sector = scene.instantiate()
		for event in sector.events + sector.get_node("Evacuation").horde:
			# The last ones are 35% further, then they cross the fleet
			assert_true(event.asteroid_distance * 1.35 + 1000.0 < asteroid.drift_range, scene.resource_path.get_file())
		sector.free()
	game.free()

func _shoot_at_origin(side: String) -> Node2D:
	var bullet = load("res://weapons/projectiles/bullet/%sBullet.tscn" % side).instantiate()
	bullet.position = Vector2(-150, 0)
	bullet.damage = 5
	bullet.velocity = Vector2(500, 0)
	_world.add_child(bullet)
	return bullet

## Did it stop there? It is still for the time of its impact, then gone.
func _is_stopped(bullet) -> bool:
	for i in 36:
		await get_tree().physics_frame
		if not is_instance_valid(bullet) or bullet.velocity == Vector2.ZERO:
			return true
	return false

## With its ore or without, a still rock is a wall for everyone's bullets
func test_a_still_asteroid_stops_the_bullets_even_empty():
	var asteroid = ASTEROID_SCENE.instantiate()
	_world.add_child(asteroid)
	var health_system = asteroid.get_node("HealthSystem")
	assert_true(await _is_stopped(_shoot_at_origin("Enemy")))
	assert_true(health_system.is_full_hp(), "the enemies don't mine it for us")
	assert_true(await _is_stopped(_shoot_at_origin("Player")))
	assert_false(health_system.is_full_hp())
	HealthSystem.hit_health_system(asteroid, 100000)
	assert_false(asteroid.is_in_group(Groups.RESOURCES_DEPOSIT))
	var ore = FlockResources.get_resources()
	assert_true(await _is_stopped(_shoot_at_origin("Enemy")), "empty, it still hides the pilot")
	assert_true(await _is_stopped(_shoot_at_origin("Player")), "and the enemies")
	assert_eq(FlockResources.get_resources(), ore, "nothing more to mine")

## The meteors are no wall
func test_a_drifting_asteroid_does_not_stop_the_enemy_bullets():
	var asteroid = ASTEROID_SCENE.instantiate()
	_world.add_child(asteroid)
	asteroid.drift(Vector2.ZERO)
	assert_false(await _is_stopped(_shoot_at_origin("Enemy")))
	HealthSystem.hit_health_system(asteroid, 100000)
	assert_false(await _is_stopped(_shoot_at_origin("Player")), "broken apart, nothing is left of it")

## The ships waiting for the pilot are out of the fight: a meteor goes through them, and through their shield
func test_a_drifting_asteroid_goes_through_the_ships_waiting_for_the_pilot():
	for path in ["CivilianShip", "TransportShip", "TurretShip", "SmallShieldShip", "ShieldShip"]:
		var ship = load("res://ships/civilians/%s.tscn" % path).instantiate()
		var stranded = StrandedShips.new()
		stranded.add_child(ship)
		_world.add_child(stranded)
		var asteroid = ASTEROID_SCENE.instantiate()
		asteroid.position = Vector2(300, 0)
		_world.add_child(asteroid)
		asteroid.drift(Vector2.LEFT * 400.0)
		for i in 60 * 1.5:
			await get_tree().physics_frame
		assert_true(asteroid.has_resources, "%s: it goes on its way" % path)
		assert_true(ship.get_node("HealthSystem").is_full_hp(), path)
		var shield = ship.get_node_or_null("Shield")
		if shield != null:
			assert_true(shield.health_system.is_full_hp(), "%s: nor its shield" % path)
		# Once in the fleet, it is hit like the others
		ship.join_fleet()
		var second = ASTEROID_SCENE.instantiate()
		second.position = Vector2(300, 0)
		_world.add_child(second)
		second.drift(Vector2.LEFT * 400.0)
		for i in 60 * 1.5:
			await get_tree().physics_frame
			if not second.has_resources:
				break
		assert_false(second.has_resources, "%s: back in the fleet" % path)
		stranded.free()
