extends TestCase

var title_card: Control

func before_each():
	title_card = load("res://cinematics/title-card/TitleCard.tscn").instantiate()
	add_child(title_card)

func after_each():
	title_card.free()

## Game plays it from a timer, after the frame's animations: the frame is drawn as play() leaves it
func test_does_not_flash_before_the_stamp():
	await get_tree().create_timer(0.05).timeout
	title_card.play(0.1)
	assert_false(title_card.visible, "hidden until the animation's first frame")
	while not title_card.visible:
		await next_frame()
	assert_true(title_card.get_node("Center/Content").modulate.a < 0.5, "it starts see-through")

func test_shows_then_goes_away():
	title_card.play(0.1)
	await get_tree().create_timer(1.0).timeout
	assert_true(title_card.visible, "the title shows")
	assert_almost_eq(title_card.get_node("Center/Content").modulate.a, 1.0)
	await get_tree().create_timer(1.0).timeout
	assert_false(title_card.visible, "the title is gone")
