extends TestCase

## The homing missiles of both sides, and their launchers

const PLAYER_MISSILE = preload("res://weapons/projectiles/missile/PlayerMissile.tscn")
const ENEMY_MISSILE = preload("res://weapons/projectiles/missile/EnemyMissile.tscn")
const BASE_ENEMY = preload("res://ships/enemies/base-enemy/BaseEnemy.tscn")

var _world: AbstractWorld

func before_each():
	_world = load("res://world/AbstractWorld.tscn").instantiate()
	for node in ["Flock/MotherShip", "Player", "Wormhole"]:
		_world.get_node(node).position = Vector2(50000, 50000)
	add_child(_world)
	_world.process_mode = Node.PROCESS_MODE_ALWAYS

func after_each():
	_world.free()
	WorldReference.current_world = null

func _add_enemy(scene: PackedScene, place: Vector2) -> AbstractShip:
	var enemy = scene.instantiate()
	enemy.position = place
	_world.enemies.add_child(enemy)
	# It stays there
	enemy.set_physics_process(false)
	enemy.behavior.set_physics_process(false)
	return enemy

func _launch(scene: PackedScene, angle: float, target: Node2D) -> Missile:
	var missile: Missile = scene.instantiate()
	missile.launch(Vector2.ZERO, angle, 420.0, 50, 1.0, target)
	return missile

func _wait(seconds: float):
	for i in roundi(seconds * 60):
		await get_tree().physics_frame

func test_a_missile_turns_toward_its_target():
	var enemy = _add_enemy(BASE_ENEMY, Vector2(400, 0))
	_launch(PLAYER_MISSILE, PI / 2, enemy)
	await _wait(3.5)
	assert_eq(enemy.health_system.health, enemy.health_system.max_health - 50)

func test_a_missile_finds_another_target_when_its_own_is_gone():
	var gone = _add_enemy(BASE_ENEMY, Vector2(400, 0))
	var other = _add_enemy(BASE_ENEMY, Vector2(300, 250))
	_launch(PLAYER_MISSILE, 0.0, gone)
	gone.free()
	await _wait(3.5)
	assert_true(other.health_system.is_hurt())

func test_a_missile_burns_out():
	var missile = _launch(PLAYER_MISSILE, 0.0, null)
	await _wait(missile.lifetime + 0.5)
	assert_false(is_instance_valid(missile))

func test_a_missile_hits_the_shields_harder():
	var enemy = _add_enemy(load("res://ships/enemies/shield-enemy/ShieldEnemy.tscn"), Vector2(500, 0))
	var shield: HealthSystem = enemy.get_node("Shield").health_system
	_launch(PLAYER_MISSILE, 0.0, enemy)
	await _wait(2.0)
	assert_eq(shield.health, shield.max_health - 100)
	assert_true(enemy.health_system.is_full_hp(), "the shield stopped it")

func test_the_missiles_of_the_enemies_chase_the_fleet():
	var ship = civilian_scene("ShieldShip").instantiate()
	ship.position = Vector2(700, 0)
	_world.flock.add_child(ship)
	ship.set_physics_process(false)
	var shield: HealthSystem = ship.get_node("Shield").health_system
	_launch(ENEMY_MISSILE, 0.5, null)
	var before = shield.health
	await _wait(2.5)
	assert_true(shield.health < before)

func test_the_launchers_reload_slower_than_the_guns():
	for paths in [["res://weapons/turrets/missile-turrets/FleetMissileTurret.tscn", "res://weapons/turrets/bullet-turrets/FleetBulletTurret.tscn"],
			["res://ships/enemies/EnemyMissileTurret.tscn", "res://ships/enemies/EnemyBulletTurret.tscn"]]:
		var launcher = load(paths[0]).instantiate()
		var gun = load(paths[1]).instantiate()
		assert_true(launcher.shots_per_second < gun.shots_per_second / 4.0, paths[0])
		assert_eq(launcher.turret_allegiance, gun.turret_allegiance, paths[0])
		launcher.free()
		gun.free()
