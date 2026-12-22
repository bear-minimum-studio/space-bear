extends TestCase

func test_the_sprite_follows_the_size_whatever_it_was_before():
	var shield: Shield = load("res://shared/shield/Shield.tscn").instantiate()
	add_child(shield)
	var scale_at_100 = shield.sprite_2d.scale.x
	shield.shield_size = 50.0
	shield.shield_size = 200.0
	assert_almost_eq(shield.sprite_2d.scale.x, scale_at_100 * 2.0)
	shield.free()
