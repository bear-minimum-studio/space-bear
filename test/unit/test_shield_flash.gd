extends TestCase

var shield: Shield

func before_each():
	shield = load("res://components/shield/Shield.tscn").instantiate()
	add_child(shield)

func after_each():
	shield.free()

func _hit_intensity() -> float:
	return shield.sprite_2d.material.get_shader_parameter("hit_intensity")

func _wait(seconds: float):
	await get_tree().create_timer(seconds).timeout

func test_a_single_hit_makes_the_shield_pop():
	shield.health_system.on_hit(1)
	await _wait(Shield.HIT_FLASH_RISE + 0.02)
	assert_true(_hit_intensity() > Shield.HIT_FLASH_MIN_INTENSITY * 0.8, "glows at %s" % _hit_intensity())
	assert_true(shield.sprite_2d.modulate.r > 1.5, "brighter than usual")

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
