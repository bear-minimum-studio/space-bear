extends TestCase

var camera: Camera2D
var target: Node2D

func before_each():
	camera = Camera2D.new()
	camera.set_script(load("res://world/Camera.gd"))
	camera.zoom = Vector2(0.3, 0.3)
	add_child(camera)
	target = Node2D.new()
	target.position = Vector2(400, -200)
	add_child(target)

func after_each():
	camera.free()
	if is_instance_valid(target):
		target.free()

func _tweens_on_camera() -> int:
	return get_tree().get_processed_tweens().size()

func test_focus_moves_toward_the_node_without_piling_up_tweens():
	var tweens_before = _tweens_on_camera()
	camera.do_focus_animation(target)
	for i in 10:
		await next_frame()
	assert_eq(_tweens_on_camera(), tweens_before, "no tween created while following")
	await get_tree().create_timer(camera.focus_zoom_animation_speed * 5).timeout
	assert_true(camera.focus_offset.distance_to(target.global_position) < 40.0,
		"the camera reached the node, offset %s" % camera.focus_offset)
	assert_true(camera.zoom.x > 0.3, "the camera zoomed in")

func test_closing_the_upgrades_goes_back_to_the_player():
	camera.do_focus_animation(target)
	for i in 10:
		await next_frame()
	Events.closing_ship_upgrades.emit()
	await get_tree().create_timer(camera.focus_zoom_animation_speed + 0.1).timeout
	assert_eq(camera.focus_offset, Vector2.ZERO)
	assert_eq(camera.zoom, Vector2(0.3, 0.3))

func test_a_focused_node_that_is_destroyed_stops_the_focus():
	camera.do_focus_animation(target)
	await next_frame()
	target.free()
	await next_frame()
	assert_false(camera.do_focus_on_node_animation)
