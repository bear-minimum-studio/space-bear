extends TestCase

## The enemies that protect and repair the others

const SHIELD = preload("res://ships/enemies/shield-enemy/ShieldEnemy.tscn")
const HEALING = preload("res://ships/enemies/healing-enemy/HealingEnemy.tscn")
const BASE_ENEMY = preload("res://ships/enemies/base-enemy/BaseEnemy.tscn")

var _world: AbstractWorld

func before_each():
	_world = load("res://world/AbstractWorld.tscn").instantiate()
	_world.get_node("Wormhole").position = Vector2(50000, 0)
	add_child(_world)
	_world.mother_ship.set_physics_process(false)

func after_each():
	_world.free()
	WorldReference.current_world = null

func _add_enemy(scene: PackedScene, place: Vector2) -> AbstractShip:
	var enemy = scene.instantiate()
	enemy.position = place
	_world.enemies.add_child(enemy)
	return enemy

func _hold(enemy: AbstractShip):
	enemy.set_physics_process(false)
	enemy.behavior.set_physics_process(false)

func _disarm(enemy: AbstractShip):
	for turret in enemy.get_node("Turrets").get_children():
		turret.free()

func _wait(seconds: float):
	for i in roundi(seconds * 60):
		await get_tree().physics_frame

func test_a_support_stays_still_behind_the_enemy_it_supports():
	var fighter = _add_enemy(BASE_ENEMY, _world.mother_ship.global_position + Vector2(1500, 0))
	_hold(fighter)
	for scene in [SHIELD, HEALING]:
		var support = _add_enemy(scene, fighter.global_position + Vector2(300, 300))
		await _wait(10.0)
		assert_eq(support.behavior.ward, fighter)
		var distance = support.global_position.distance_to(fighter.global_position)
		assert_true(distance < support.behavior.escort_distance + support.behavior.slack, "%d away" % distance)
		assert_true(support.velocity.length() < 5.0, "it hardly moves")
		assert_true(support.global_position.x > fighter.global_position.x, "away from the fleet")
		support.free()

func test_a_support_alone_comes_to_the_fleet():
	var start = _world.mother_ship.global_position + Vector2(1500, 0)
	var support = _add_enemy(SHIELD, start)
	var fighter = _add_enemy(BASE_ENEMY, start)
	_hold(fighter)
	await _wait(1.0)
	fighter.free()
	await _wait(5.0)
	assert_true(support.global_position.distance_to(_world.mother_ship.global_position) < 1300.0)

func test_a_healer_repairs_the_enemies_and_not_the_fleet():
	var fighter = _add_enemy(BASE_ENEMY, _world.mother_ship.global_position + Vector2(3000, 0))
	_hold(fighter)
	var healer = _add_enemy(HEALING, fighter.global_position + Vector2(100, 0))
	var ship = civilian_scene("CivilianShip").instantiate()
	ship.position = healer.global_position + Vector2(0, 60)
	_world.flock.add_child(ship)
	ship.set_physics_process(false)
	_disarm(fighter)
	fighter.health_system.on_hit(100)
	ship.health_system.on_hit(1)
	await _wait(2.0)
	assert_true(fighter.health_system.health > fighter.health_system.max_health - 100)
	assert_eq(ship.health_system.health, ship.health_system.max_health - 1)

## The healers of the fleet don't repair the enemies either
func test_a_healer_of_the_fleet_leaves_the_enemies_alone():
	var fighter = _add_enemy(BASE_ENEMY, _world.mother_ship.global_position + Vector2(3000, 0))
	_hold(fighter)
	_disarm(fighter)
	var ship = civilian_scene("HealingShip").instantiate()
	ship.position = fighter.global_position + Vector2(100, 0)
	_world.flock.add_child(ship)
	ship.set_physics_process(false)
	fighter.health_system.on_hit(50)
	await _wait(2.0)
	assert_eq(fighter.health_system.health, fighter.health_system.max_health - 50)

func test_the_shield_covers_its_neighbors_until_it_breaks():
	var fighter = _add_enemy(BASE_ENEMY, _world.mother_ship.global_position + Vector2(3000, 0))
	_hold(fighter)
	var support = _add_enemy(SHIELD, fighter.global_position + Vector2(90, 0))
	_hold(support)
	var shield: Shield = support.get_node("Shield")
	await _wait(0.2)
	var laser_hit = func():
		var laser = load("res://weapons/projectiles/laser/Laser.tscn").instantiate()
		_world.add_child(laser)
		laser.init(600.0, _world.player, 20)
		laser.global_position = fighter.global_position - Vector2(400, 0)
		laser.shoot()
	laser_hit.call()
	assert_true(fighter.health_system.is_full_hp(), "the shield stops the lasers")
	assert_eq(shield.health_system.health, shield.max_health - 20)
	shield.health_system.on_hit(10000)
	await _wait(0.2)
	laser_hit.call()
	assert_true(fighter.health_system.is_hurt(), "nothing protects it anymore")

func test_an_elite_shield_is_tougher():
	var support = SHIELD.instantiate()
	var normal = support.get_node("Shield").max_health
	support.strengthen(1.5)
	assert_eq(support.get_node("Shield").max_health, roundi(normal * 1.5))
	support.free()
