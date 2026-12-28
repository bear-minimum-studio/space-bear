extends TestCase

var ship: AbstractCivilianShip
var bar: Control

func before_each():
	ship = load("res://ships/civilians/civilian-ship/CivilianShip.tscn").instantiate()
	add_child(ship)
	bar = ship.health_bar
	bar.hide_timer.wait_time = 0.1

func after_each():
	ship.free()

func _wait(seconds: float):
	await get_tree().create_timer(seconds).timeout

func test_a_hit_during_the_fade_out_brings_the_bar_back():
	HealthSystem.hit_health_system(ship, 1)
	await _wait(0.4)
	assert_true(bar.modulate.a < 1.0, "fading out")
	bar.hide_timer.wait_time = 5.0
	HealthSystem.hit_health_system(ship, 1)
	await _wait(1.2)
	assert_almost_eq(bar.modulate.a, 1.0, 0.01, "still there until the timer runs out")

func test_the_bar_goes_away_after_a_hit():
	HealthSystem.hit_health_system(ship, 1)
	await _wait(1.4)
	assert_almost_eq(bar.modulate.a, 0.0, 0.01)

func test_the_bar_of_a_selected_ship_stays():
	ship.select()
	HealthSystem.hit_health_system(ship, 1)
	await _wait(1.4)
	assert_almost_eq(bar.modulate.a, 1.0, 0.01)
	ship.unselect()
	assert_almost_eq(bar.modulate.a, 0.0, 0.01)
