extends TestCase

const ENEMIES = {
	"res://ships/enemies/base-enemy/BaseEnemy.tscn": 0.8,
	"res://ships/enemies/enemy/Enemy.tscn": 0.8,
	"res://ships/enemies/vulture-enemy/VultureEnemy.tscn": 1.35,
	"res://ships/enemies/swarm-enemy/SwarmEnemy.tscn": 0.8,
	"res://ships/enemies/missile-enemy/MissileEnemy.tscn": 0.8,
}

const ENEMY_TURRET_ICON = preload("res://weapons/turrets/tourelle_ennemie.png")
const ENEMY_BULLET = preload("res://weapons/projectiles/bullet/projectile_ennemi.png")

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

## Whatever ship they chase, they circle around the whole fleet without coming close to any ship,
## and stay close enough to shoot. Only the vulture dives into it.
func test_enemies_bombard_the_fleet_from_a_distance():
	var fleet = []
	for x in 4:
		for y in 3:
			var ship = CharacterBody2D.new()
			ship.add_to_group(Groups.ALLY)
			_world.add_child(ship)
			ship.global_position = Vector2(x, y) * 100.0
			fleet.append(ship)
	for path in ENEMIES:
		if "Vulture" in path:
			continue
		var enemy = load(path).instantiate()
		_world.add_child(enemy)
		enemy.set_physics_process(false)
		enemy.global_position = Vector2(-800, 50)
		var turret_range = enemy.get_node("Turrets").get_child(0).turret_range
		var closest = INF
		var distance = INF
		# 40 s, without waiting for them
		for i in 2400:
			enemy.behavior._physics_process(1.0 / 60.0)
			enemy._set_rotation_target()
			enemy.rotation = lerp_angle(enemy.rotation, enemy.rotation_target, enemy.rotation_speed / 60.0)
			enemy._set_velocity(1.0 / 60.0)
			enemy.global_position += enemy.velocity / 60.0
			var nearest = Helpers.find_nearest_node(enemy, fleet)
			distance = enemy.global_position.distance_to(nearest.global_position)
			closest = minf(closest, distance)
		assert_true(closest > 0.6 * turret_range, "%s came as close as %d" % [path.get_file(), closest])
		assert_true(distance < turret_range, "%s ended out of range, at %d" % [path.get_file(), distance])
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
	var enemy = load("res://ships/enemies/base-enemy/BaseEnemy.tscn").instantiate()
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
	var enemy = load("res://ships/enemies/base-enemy/BaseEnemy.tscn").instantiate()
	_world.add_child(enemy)
	HealthSystem.hit_health_system(enemy, 100000)
	assert_eq(FlockResources.get_resources(), FlockResources.initial_resources)
	WorldReference.current_world = previous_world
	bonus_world.free()
	FlockResources.reset()

## Their red is in their images, no material repaints them
func test_enemies_have_their_colors_in_their_images():
	for path in ENEMIES:
		var enemy = load(path).instantiate()
		_world.add_child(enemy)
		for turret in enemy.get_node("Turrets").get_children():
			assert_eq(turret.get_node("Icon").texture, ENEMY_TURRET_ICON, path.get_file())
			assert_null(turret.get_node("Icon").material, path.get_file())
		assert_null(enemy.get_node("Ship").material, path.get_file())
		enemy.free()
	var bullet = load("res://weapons/projectiles/bullet/EnemyBullet.tscn").instantiate()
	assert_eq(bullet.get_node("Sprite").texture, ENEMY_BULLET)
	assert_null(bullet.get_node("Sprite").material)
	bullet.free()
