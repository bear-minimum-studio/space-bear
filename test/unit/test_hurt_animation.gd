extends TestCase

const HurtAnimationScene = preload("res://components/health/HurtAnimation.tscn")

var hurt_animation: Node
var sprite: Node2D

func before_each():
	sprite = Node2D.new()
	sprite.scale = Vector2(2, 2)
	add_child(sprite)
	hurt_animation = HurtAnimationScene.instantiate()
	add_child(hurt_animation)

func after_each():
	hurt_animation.free()
	sprite.free()

func _wait(seconds: float):
	await get_tree().create_timer(seconds).timeout

func test_a_hit_flashes_then_goes_back_to_white():
	hurt_animation.animate_hurt(sprite)
	assert_true(sprite.modulate.r > 1.0, "the sprite flashes brighter than white")
	await _wait(0.3)
	assert_eq(sprite.modulate, Color.WHITE)

func test_a_burst_of_hits_does_not_pile_up_tweens():
	var tweens_before = get_tree().get_processed_tweens().size()
	for i in 20:
		hurt_animation.animate_hurt(sprite)
		hurt_animation.punch(sprite, 0.1)
	# Killed tweens leave the tree on the next frame
	await next_frame()
	assert_eq(get_tree().get_processed_tweens().size(), tweens_before + 2, "one color tween and one punch tween")

func test_punches_in_a_row_go_back_to_the_resting_scale():
	for i in 5:
		hurt_animation.punch(sprite, 0.1)
		await next_frame()
	assert_true(sprite.scale.x > 2.0, "the sprite swells")
	await _wait(0.3)
	assert_eq(sprite.scale, Vector2(2, 2))
