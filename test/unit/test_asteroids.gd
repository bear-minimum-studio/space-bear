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
