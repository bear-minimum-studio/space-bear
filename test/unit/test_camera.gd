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
	# Fewer when the ones of the previous tests end meanwhile
	assert_true(_tweens_on_camera() <= tweens_before, "no tween created while following")
	await get_tree().create_timer(camera.focus_zoom_animation_speed * 5).timeout
	assert_true(camera.focus_offset.distance_to(target.global_position) < 40.0,
		"the camera reached the node, offset %s" % camera.focus_offset)
	assert_true(camera.zoom.x > 0.3, "the camera zoomed in")

func _open_the_upgrades_of(path: String):
	target.free()
	target = load(path).instantiate()
	target.position = Vector2(400, -200)
	add_child(target)
	target.process_mode = Node.PROCESS_MODE_DISABLED
	camera.make_current()
	Events.opening_ship_upgrades.emit(target)
	await get_tree().create_timer(camera.focus_zoom_animation_speed * 10).timeout

func test_the_ship_to_upgrade_leaves_room_for_the_menu():
	await _open_the_upgrades_of("res://ships/civilians/transport-ship/TransportShip.tscn")
	var place = target.get_global_transform_with_canvas().origin / camera.get_viewport_rect().size
	assert_true(place.distance_to(camera.upgrade_screen_place) < 0.02, "it is at %s" % place)

func test_the_small_ships_are_seen_closer():
	await _open_the_upgrades_of("res://ships/civilians/transport-ship/TransportShip.tscn")
	var large_ship_zoom = camera.zoom.x
	await _open_the_upgrades_of("res://ships/civilians/civilian-ship/CivilianShip.tscn")
	assert_true(camera.zoom.x > large_ship_zoom)
	assert_true(large_ship_zoom > 0.3)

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

func _shake_at(distance: float, falloff := 1.0) -> float:
	camera._shake = 0.0
	target.global_position = camera.get_screen_center_position() + Vector2(distance, 0)
	GameCamera.shake_from(target, 10.0, falloff)
	return camera._shake

func test_the_shake_depends_on_the_distance():
	camera.make_current()
	assert_almost_eq(_shake_at(0.0), 10.0, 0.01)
	assert_almost_eq(_shake_at(GameCamera.SHAKE_RANGE / 2.0), 5.0, 0.01)
	assert_almost_eq(_shake_at(GameCamera.SHAKE_RANGE / 2.0, 2.0), 2.5, 0.01)
	assert_almost_eq(_shake_at(GameCamera.SHAKE_RANGE * 2.0), 0.0)
