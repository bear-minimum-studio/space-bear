extends TestCase

var shield: Shield

func before_each():
	shield = load("res://shared/shield/Shield.tscn").instantiate()
	add_child(shield)
	# The first frames after loading the scene are long: the flash would be over in one of them
	for i in 3:
		await next_frame()

func after_each():
	shield.free()

func _hit_intensity() -> float:
	return shield.sprite_2d.material.get_shader_parameter("hit_intensity")

func _wait(seconds: float):
	await get_tree().create_timer(seconds).timeout

## The peak of the flash, rather than the glow at a given time: a long frame could skip it
func test_a_single_hit_makes_the_shield_pop():
	shield.health_system.on_hit(1)
	var peak_intensity = 0.0
	var peak_brightness = 0.0
	var end = Time.get_ticks_msec() + int((Shield.HIT_FLASH_RISE + Shield.HIT_FLASH_FALL) * 1000)
	while Time.get_ticks_msec() < end:
		await next_frame()
		peak_intensity = maxf(peak_intensity, _hit_intensity())
		peak_brightness = maxf(peak_brightness, shield.sprite_2d.modulate.r)
	assert_true(peak_intensity > Shield.HIT_FLASH_MIN_INTENSITY * 0.8, "glows at %s" % peak_intensity)
	assert_true(peak_brightness > 1.5, "brighter than usual")

func test_the_glow_fades_after_the_hit():
	shield.health_system.on_hit(1)
	await _wait(Shield.HIT_FLASH_RISE + Shield.HIT_FLASH_FALL + 0.1)
	assert_almost_eq(_hit_intensity(), 0.0, 0.01)
	assert_eq(shield.sprite_2d.modulate, Color.WHITE)

func test_a_burst_of_hits_stays_capped():
	for i in 20:
		shield.health_system.on_hit(1)
		await next_frame()
	assert_true(_hit_intensity() <= 1.0)
