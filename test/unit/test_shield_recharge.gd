extends TestCase

## A shield recharges once nothing hits it for a while, or once it broke. Then, hits don't stop it anymore.

const DELAY = 1.0

var shield: Shield

func before_each():
	shield = load("res://shared/shield/Shield.tscn").instantiate()
	shield.max_health = 100
	shield.recharge_delay_seconds = DELAY
	add_child(shield)
	await next_frame()

func after_each():
	shield.free()

func _health() -> int:
	return shield.health_system.health

## Hit by 1, that many times per second
func _under_fire(seconds: float, hits_per_second: float):
	var elapsed = 0.0
	var hits = 0
	while elapsed < seconds:
		await next_frame()
		elapsed += get_process_delta_time()
		while hits < elapsed * hits_per_second:
			shield.health_system.on_hit(1)
			hits += 1

func test_it_waits_before_recharging():
	shield.health_system.on_hit(50)
	await get_tree().create_timer(DELAY * 0.8).timeout
	assert_eq(_health(), 50)
	await get_tree().create_timer(DELAY * 0.2 + Shield.RECHARGE_DURATION).timeout
	assert_eq(_health(), 100)

func test_it_does_not_recharge_under_fire():
	await _under_fire(DELAY * 2.5, 20)
	assert_almost_eq(_health(), 50, 2, "only the hits count")
	await get_tree().create_timer(DELAY * 0.8).timeout
	assert_almost_eq(_health(), 50, 2, "nor right after")
	await get_tree().create_timer(DELAY * 0.2 + Shield.RECHARGE_DURATION).timeout
	assert_eq(_health(), 100, "but once it is left alone")

func test_a_recharge_goes_on_under_fire():
	shield.health_system.on_hit(80)
	await get_tree().create_timer(DELAY + 0.05).timeout
	await _under_fire(Shield.RECHARGE_DURATION, 20)
	assert_true(_health() >= 80, "it filled up under fire: %s" % _health())

func test_hits_during_the_recharge_take_health_away():
	shield.health_system.on_hit(80)
	await get_tree().create_timer(DELAY + Shield.RECHARGE_DURATION * 0.3).timeout
	var before = _health()
	assert_true(before > 20 and before < 100, "recharging: %s" % before)
	shield.health_system.on_hit(10)
	assert_eq(_health(), before - 10)
	await get_tree().create_timer(0.1).timeout
	assert_true(_health() > before - 10, "and it goes on")

func test_enough_fire_breaks_it_then_it_comes_back():
	shield.health_system.on_hit(100)
	assert_eq(shield.collision_layer, 0, "down")
	await get_tree().create_timer(Shield.BREAK_DURATION + DELAY + Shield.RECHARGE_DURATION + 0.3).timeout
	assert_eq(_health(), 100)
	assert_ne(shield.collision_layer, 0)

func test_a_broken_one_holds_when_it_comes_back_under_fire():
	shield.health_system.on_hit(100)
	await get_tree().create_timer(Shield.BREAK_DURATION + DELAY).timeout
	await _under_fire(Shield.RECHARGE_DURATION + 0.3, 30)
	assert_true(_health() > 60, "it filled up: %s" % _health())

func test_each_recharge_needs_a_new_countdown():
	shield.health_system.on_hit(10)
	await get_tree().create_timer(DELAY + Shield.RECHARGE_DURATION).timeout
	assert_eq(_health(), 100)
	shield.health_system.on_hit(10)
	await get_tree().create_timer(DELAY * 0.8).timeout
	assert_eq(_health(), 90)
