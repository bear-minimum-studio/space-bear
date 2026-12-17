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
	# As in a saved scene, where find_child() looks for it
	health.owner = ship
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
