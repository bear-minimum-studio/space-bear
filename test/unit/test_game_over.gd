extends TestCase

## The game over screen restarts the run, whatever is pressed before

var game: Node2D
var restarts: int

func before_each():
	FlockResources.reset()
	game = load("res://game/Game.tscn").instantiate()
	# As the main scene: paused with the tree (the test runner itself never pauses)
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	await Events.game_ready
	# Counts the restarts instead of reloading the test runner
	Events.restart.disconnect(game._on_restart)
	restarts = 0
	Events.restart.connect(_count_restart)

func after_each():
	Events.restart.disconnect(_count_restart)
	get_tree().paused = false
	Engine.time_scale = 1.0
	game.free()
	WorldReference.current_world = null
	FlockResources.reset()

func _count_restart():
	restarts += 1

func _press(event: InputEvent):
	event.pressed = true
	Input.parse_input_event(event)
	await get_tree().process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await get_tree().process_frame

func _key(keycode: Key) -> InputEventKey:
	var event = InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	return event

func _click() -> InputEventMouseButton:
	var event = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	return event

func _die():
	game.world.player.get_node("HealthSystem").on_hit(100000)
	await get_tree().process_frame

func _wait_restart_delay():
	await game.game_over.get_node("AnimationPlayer").animation_finished
	await get_tree().process_frame

func test_space_restarts():
	await _die()
	assert_true(game.game_over.visible)
	await _wait_restart_delay()
	await _press(_key(KEY_SPACE))
	assert_eq(restarts, 1)

func test_a_click_restarts_but_not_right_away():
	await _die()
	await _press(_click())
	assert_eq(restarts, 0, "a shot fired as the pilot dies does not restart")
	await get_tree().create_timer(1.0, true, false, true).timeout
	await _press(_click())
	assert_eq(restarts, 0, "nor before there was time to read")
	await _wait_restart_delay()
	await _press(_click())
	assert_eq(restarts, 1)

func test_escape_does_not_get_in_the_way():
	await _die()
	await _press(_key(KEY_ESCAPE))
	assert_false(game.pause_menu.visible, "no pause menu over the game over")
	assert_true(get_tree().paused, "the run stays over")
	await _wait_restart_delay()
	await _press(_key(KEY_SPACE))
	assert_eq(restarts, 1)

func test_on_a_touch_screen_only_the_button_restarts():
	InputMode.use_touch()
	await _die()
	assert_eq(TouchControls._layout_for_scene(), TouchControls.Layout.END)
	await _wait_restart_delay()
	await _press(_click())
	assert_eq(restarts, 0, "touching anywhere does not")
	TouchControls._set_layout(TouchControls.Layout.END)
	TouchControls._press_button(true)
	await get_tree().process_frame
	assert_eq(restarts, 1)
	TouchControls._press_button(false)
	TouchControls._set_layout(TouchControls.Layout.NONE)
	InputMode.use_mouse()
