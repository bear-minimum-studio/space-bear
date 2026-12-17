extends TestCase

func _node_at(position: Vector2) -> Node2D:
	var node = Node2D.new()
	node.position = position
	add_child(node)
	return node

func test_find_nearest_and_furthest_node():
	var reference = _node_at(Vector2.ZERO)
	var near = _node_at(Vector2(10, 0))
	var middle = _node_at(Vector2(0, 50))
	var far = _node_at(Vector2(-100, -100))
	var others = [middle, far, near]
	assert_eq(Helpers.find_nearest_node(reference, others), near)
	assert_eq(Helpers.find_furthest_node(reference, others), far)

func test_find_nearest_node_of_nothing_is_null():
	assert_null(Helpers.find_nearest_node(_node_at(Vector2.ZERO), []))

func test_angle_to_trigonometry_range():
	assert_almost_eq(Helpers.angle_to_trigonometry_range(0.0), 0.0)
	assert_almost_eq(Helpers.angle_to_trigonometry_range(3 * PI / 2), -PI / 2)
	assert_almost_eq(Helpers.angle_to_trigonometry_range(-3 * PI / 2), PI / 2)
	assert_almost_eq(Helpers.angle_to_trigonometry_range(4 * PI + 0.5), 0.5)

func test_find_in_array():
	assert_eq(Helpers.find_in_array([1, 4, 7], func(x): return x > 3), 4)
	assert_null(Helpers.find_in_array([1, 2], func(x): return x > 3))

func test_get_velocity():
	var rigid = RigidBody2D.new()
	rigid.linear_velocity = Vector2(1, 2)
	var character = CharacterBody2D.new()
	character.velocity = Vector2(3, 4)
	assert_eq(Helpers.get_velocity(rigid), Vector2(1, 2))
	assert_eq(Helpers.get_velocity(character), Vector2(3, 4))
	rigid.free()
	character.free()
