extends TestCase

## The ships brought back fly around the meteors on their way

const ASTEROID_SCENE = preload("res://world/asteroids/Asteroid.tscn")
const DESTINATION = Vector2(1500, 0)

var _space: Node2D

func before_each():
	_space = Node2D.new()
	add_child(_space)

func after_each():
	_space.free()

func _ship(ship_name: String) -> AbstractCivilianShip:
	var ship = civilian_scene(ship_name).instantiate()
	_space.add_child(ship)
	ship.join_fleet()
	return ship

func _meteor(place: Vector2, velocity: Vector2):
	var asteroid = ASTEROID_SCENE.instantiate()
	asteroid.resize(0.55)
	asteroid.position = place
	_space.add_child(asteroid)
	asteroid.drift(velocity)

## A shower like the ones of the sectors, aimed at where a ship flying from there at that speed would be
func _shower(from: Vector2, speed: float, random_seed: int):
	var random = RandomNumberGenerator.new()
	random.seed = random_seed
	for i in 10:
		var behind = random.randf_range(300.0, 1280.0)
		_meteor(from + Vector2(speed * 5.0 + (i - 4.5) * 100.0, -behind), Vector2(0, 130.0 * random.randf_range(0.85, 1.15)))

## Flies for 14 s. Returns how many of the ships got hit.
func _count_hurt(ships: Array) -> int:
	for i in 60 * 14:
		await get_tree().physics_frame
	return ships.filter(func(ship): return not ship.health_system.is_full_hp()).size()

func test_without_meteors_it_flies_straight_at_its_normal_speed():
	var ship = _ship("CivilianShip")
	ship.behavior.fly_alone_to(DESTINATION)
	for i in 120:
		await get_tree().physics_frame
	assert_almost_eq(ship.velocity.length(), ship.speed, 1.0)
	assert_almost_eq(ship.position.y, 0.0, 1.0)

func test_a_ship_flying_alone_goes_around_a_shower():
	var dodging = []
	var straight_on = []
	# Side by side, too far apart to meet
	for i in 20:
		for ships in [dodging, straight_on]:
			var ship = _ship(["CivilianShip", "TransportShip"][i % 2])
			ship.position = Vector2(i * 6000.0, 0.0 if ships == dodging else 20000.0)
			if ships == dodging:
				ship.behavior.fly_alone_to(ship.position + DESTINATION)
			else:
				ship.behavior.head_for(ship.position + DESTINATION)
			_shower(ship.position, ship.speed, i)
			ships.append(ship)
	var hurt = await _count_hurt(dodging)
	var hurt_straight_on = straight_on.filter(func(ship): return not ship.health_system.is_full_hp()).size()
	assert_true(hurt_straight_on >= 8, "the showers are a threat: %d ships hit" % hurt_straight_on)
	# A dense shower may leave no way out
	assert_true(hurt <= 1, "%d ships hit" % hurt)

## Back to the fleet too, much faster than the meteors
func test_a_ship_joining_the_fleet_goes_around_a_shower():
	var ships = []
	for i in 10:
		var leader = _ship("CivilianShip")
		leader.position = Vector2(i * 20000.0 + 2600.0, 0)
		leader.behavior.head_for(leader.position + Vector2(9000, 0))
		var ship = _ship(["CivilianShip", "TransportShip"][i % 2])
		ship.position = Vector2(i * 20000.0, 0)
		ship.behavior.join()
		ship.behavior.follow(leader, Vector2(-150, 0), Vector2.RIGHT)
		_shower(ship.position, 240.0, i)
		ships.append(ship)
	assert_eq(await _count_hurt(ships), 0, "ships hit")
	for i in ships.size():
		assert_true(ships[i].position.x - i * 20000.0 > 2000.0, "it is not held up")

func test_it_gets_to_its_destination_after_the_shower():
	var ship = _ship("CivilianShip")
	ship.behavior.fly_alone_to(Vector2(500, 0))
	_shower(ship.position, ship.speed, 1)
	for i in 60 * 25:
		await get_tree().physics_frame
		if ship.position.distance_to(Vector2(500, 0)) < 30.0:
			return
	fail("still %d away" % ship.position.distance_to(Vector2(500, 0)))
