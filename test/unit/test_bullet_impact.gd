extends TestCase

const BulletImpactScene = preload("res://weapons/projectiles/bullet/BulletImpact.tscn")

var impacts: Array[Node] = []
var target: Node2D

func before_each():
	target = Node2D.new()
	add_child(target)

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

func test_an_impact_throws_sparks():
	var impact = _new_impact()
	impact.adapt_style_then_play(target)
	assert_true(impact.sparks.emitting, "sparks fly")

func test_the_impact_is_done_once_its_sparks_are_over():
	var impact = _new_impact()
	impact.adapt_style_then_play(target)
	await impact.animation_done
	assert_false(impact.sparks.emitting)
