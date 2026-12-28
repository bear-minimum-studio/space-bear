extends TestCase

## The pilot's ship turns on itself, around the middle of its hull

var player: Player

func before_each():
	player = load("res://ships/player/Player.tscn").instantiate()
	add_child(player)
	player.controls_enabled = false

func after_each():
	player.free()

func test_the_hull_is_centered_on_the_ship():
	var sprite: Sprite2D = player.get_node("Sprites/Player")
	var hull = Rect2(sprite.texture.get_image().get_used_rect())
	# From the pixels of the image to the ship
	var middle = sprite.get_rect().position + hull.get_center()
	var offset = player.to_local(sprite.to_global(middle))
	assert_almost_eq(offset.x, 0.0, 0.1)
	assert_almost_eq(offset.y, 0.0, 0.1)

func test_the_flames_and_the_damage_follow_the_hull():
	for node in [player.flammes_up, player.flammes_down, player.flammes_left, player.flammes_right, player.damage_sprites]:
		assert_true(node.position.is_equal_approx(player.get_node("Sprites/Player").position), node.name)

func test_the_ship_turns_around_its_center():
	# The physics takes a few frames to work out the center of mass from the collision shape
	for i in 4:
		await get_tree().physics_frame
	var center = PhysicsServer2D.body_get_direct_state(player.get_rid()).center_of_mass_local
	assert_almost_eq(center.x, 0.0, 0.1)
	assert_almost_eq(center.y, 0.0, 0.1)
