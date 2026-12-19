extends TestCase

var ship: Node2D
var health: HealthSystem
var deaths = 0
var last_change: Array = []

func before_each():
	deaths = 0
	last_change = []
	ship = Node2D.new()
	health = HealthSystem.new()
	health.name = "HealthSystem"
	health.max_health = 10
	ship.add_child(health)
	add_child(ship)
	health.dead.connect(func(): deaths += 1)
	health.hp_changed.connect(func(hp, max_hp, difference): last_change = [hp, max_hp, difference])

func after_each():
	if is_instance_valid(ship):
		ship.free()

func test_starts_at_max_health():
	assert_eq(health.health, 10)
	assert_true(health.is_full_hp())

func test_hit_removes_health_and_reports_the_difference():
	health.on_hit(3)
	assert_eq(health.health, 7)
	assert_true(health.is_hurt())
	assert_eq(last_change, [7, 10, -3])

func test_dies_once_and_frees_its_ship():
	health.on_hit(15)
	health.on_hit(5)
	assert_eq(deaths, 1, "a dead ship can't die again")
	await next_frame()
	assert_false(is_instance_valid(ship), "the ship is freed on death")

func test_ship_is_kept_when_it_should_not_be_freed_on_death():
	health.should_free_on_death = false
	health.on_hit(10)
	await next_frame()
	assert_eq(deaths, 1)
	assert_true(is_instance_valid(ship))

func test_invulnerable_ignores_hits():
	health.invulnerable = true
	health.on_hit(5)
	assert_eq(health.health, 10)

func test_heal_does_not_go_over_max_health():
	health.on_hit(4)
	health.heal(100)
	assert_eq(health.health, 10)

func test_heal_to_max():
	health.on_hit(9)
	health.heal_to_max()
	assert_eq(health.health, 10)
	assert_eq(last_change, [10, 10, 9])

func test_raising_max_health_keeps_a_healthy_ship_full():
	health.max_health = 20
	assert_eq(health.health, 20)

func test_raising_max_health_keeps_a_hurt_ship_hurt():
	health.on_hit(4)
	health.max_health = 20
	assert_eq(health.health, 6)

func test_static_helpers_find_the_health_system_of_a_ship():
	HealthSystem.hit_health_system(ship, 2)
	assert_eq(health.health, 8)
	HealthSystem.heal_health_system(ship, 1)
	assert_eq(health.health, 9)
	assert_eq(HealthSystem.get_health_system(ship), health)

func test_static_helpers_ignore_the_health_system_of_a_child():
	# A shield is a child of its ship, with a health system of its own
	var shield = Node2D.new()
	var shield_health = HealthSystem.new()
	shield_health.max_health = 10
	shield.add_child(shield_health)
	ship.add_child(shield)
	ship.move_child(shield, 0)
	HealthSystem.hit_health_system(ship, 2)
	assert_eq(health.health, 8)
	assert_eq(shield_health.health, 10)
	assert_eq(HealthSystem.get_health_system(shield), shield_health)

func test_static_helpers_do_not_need_its_name():
	health.name = "Health"
	HealthSystem.hit_health_system(ship, 2)
	assert_eq(health.health, 8)

func test_a_node_without_health_system_is_ignored():
	var rock = Node2D.new()
	add_child(rock)
	HealthSystem.hit_health_system(rock, 2)
	assert_null(HealthSystem.get_health_system(rock))
	rock.free()

func test_lowering_max_health_takes_the_health_down():
	health.on_hit(2)
	health.max_health = 5
	assert_eq(health.health, 5)

func test_the_dead_are_not_healed():
	health.should_free_on_death = false
	health.on_hit(15)
	health.heal(5)
	health.heal_to_max()
	assert_eq(health.health, -5)
	assert_false(health.is_hurt(), "a dead ship is not worth healing")

func test_revive_brings_back_the_dead():
	health.should_free_on_death = false
	health.on_hit(15)
	health.revive(1)
	assert_eq(health.health, 1)
	assert_eq(last_change, [1, 10, 6])
	health.on_hit(1)
	assert_eq(deaths, 2, "a revived ship can die again")

func test_healing_without_change_says_nothing():
	health.heal(3)
	assert_eq(last_change, [])

func test_a_healable_hurt_body_is_on_the_hurt_layer_while_alive():
	var body = StaticBody2D.new()
	var body_health = HealthSystem.new()
	body_health.max_health = 10
	body_health.healable = true
	body_health.should_free_on_death = false
	body_health.hurtable_body = body
	body.add_child(body_health)
	add_child(body)
	var layer = body_health.hurt_collision_layer
	assert_false(body.get_collision_layer_value(layer))
	body_health.on_hit(3)
	assert_true(body.get_collision_layer_value(layer))
	body_health.heal_to_max()
	assert_false(body.get_collision_layer_value(layer))
	body_health.on_hit(30)
	assert_false(body.get_collision_layer_value(layer), "the dead are not healed")
	body.free()
