extends TestCase

const ENEMIES = {
	"res://ships/enemies/BaseEnemy.tscn": 0.7,
	"res://ships/enemies/Enemy.tscn": 0.7,
	"res://ships/enemies/VultureEnemy.tscn": 1.35,
	"res://ships/enemies/SwarmEnemy.tscn": 0.7,
}

var _world: Node2D

func before_each():
	# Enemies add their bonus to the current world when they die
	_world = Node2D.new()
	add_child(_world)

func after_each():
	_world.free()

## Enemies stop at a distance from their target that depends on their turret range
func test_enemies_keep_their_distance_from_their_target():
	for path in ENEMIES:
		var enemy = load(path).instantiate()
		_world.add_child(enemy)
		var turret_range = enemy.get_node("Turrets").get_child(0).turret_range
		assert_almost_eq(enemy.behavior.distance_to_target, ENEMIES[path] * turret_range, 0.001, path.get_file())
		enemy.free()

func test_an_enemy_without_turrets_still_spawns():
	var enemy = load("res://ships/enemies/AbstractEnemy.tscn").instantiate()
	_world.add_child(enemy)
	assert_true(enemy.is_inside_tree())
	enemy.free()

func test_killing_an_enemy_earns_its_bonus():
	FlockResources.reset()
	var previous_world = WorldReference.current_world
	# Only receives the bonus label: kept out of the tree, so it needs no sector content
	var bonus_world = AbstractWorld.new()
	WorldReference.current_world = bonus_world
	var enemy = load("res://ships/enemies/BaseEnemy.tscn").instantiate()
	_world.add_child(enemy)
	HealthSystem.hit_health_system(enemy, 100000)
	assert_eq(FlockResources.get_resources(), FlockResources.initial_resources + enemy.kill_bonus)
	WorldReference.current_world = previous_world
	bonus_world.free()
	FlockResources.reset()

## Once the pilot is called into the wormhole, staying behind to farm the horde pays nothing
func test_killing_an_enemy_earns_nothing_once_the_pilot_must_jump():
	FlockResources.reset()
	var previous_world = WorldReference.current_world
	var bonus_world = AbstractWorld.new()
	bonus_world.kills_pay = false
	WorldReference.current_world = bonus_world
	var enemy = load("res://ships/enemies/BaseEnemy.tscn").instantiate()
	_world.add_child(enemy)
	HealthSystem.hit_health_system(enemy, 100000)
	assert_eq(FlockResources.get_resources(), FlockResources.initial_resources)
	WorldReference.current_world = previous_world
	bonus_world.free()
	FlockResources.reset()
