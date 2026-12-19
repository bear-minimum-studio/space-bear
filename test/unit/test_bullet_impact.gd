extends TestCase

const BulletImpactScene = preload("res://weapons/projectiles/bullet/BulletImpact.tscn")

var impacts: Array[Node] = []
var target: Node2D

func before_each():
	target = Node2D.new()
	add_child(target)
	# Far enough from any earlier test's impact sound
	await get_tree().create_timer(0.1).timeout

func after_each():
	for impact in impacts:
		if is_instance_valid(impact):
			impact.queue_free()
	impacts.clear()
	target.free()

func _new_impact() -> Node:
	var impact = BulletImpactScene.instantiate()
	add_child(impact)
	impacts.append(impact)
	return impact

func test_an_impact_throws_sparks_and_sounds():
	var impact = _new_impact()
	impact.adapt_style_then_play(target)
	assert_true(impact.sparks.emitting, "sparks fly")
	assert_true(impact.hit_sound.playing, "the impact is heard")

func test_impacts_at_the_same_time_make_a_single_sound():
	var heard = 0
	for i in 10:
		var impact = _new_impact()
		impact.adapt_style_then_play(target)
		if impact.hit_sound.playing:
			heard += 1
	assert_eq(heard, 1)

func test_the_impact_is_done_once_its_sparks_and_sound_are_over():
	var impact = _new_impact()
	impact.adapt_style_then_play(target)
	await impact.animation_done
	assert_false(impact.sparks.emitting)
	assert_false(impact.hit_sound.playing)
