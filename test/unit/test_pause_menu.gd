extends TestCase

## The pause menu stays out of the way of what pauses the game on its own

var game: Node2D

func before_each():
	FlockResources.reset()
	game = load("res://game/Game.tscn").instantiate()
	# As the main scene: paused with the tree (the test runner itself never pauses)
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	await Events.game_ready

func after_each():
	InputMode.use_mouse()
	get_tree().paused = false
	Engine.time_scale = 1.0
	game.free()
	WorldReference.current_world = null
	FlockResources.reset()

func _send(action: String, pressed: bool):
	var event = InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)
	await next_frame()
	await next_frame()

func _press_pause():
	await _send("pause", true)
	await _send("pause", false)

func test_pauses_then_resumes():
	await _press_pause()
	assert_true(game.pause_menu.visible)
	assert_true(get_tree().paused)
	await _press_pause()
	assert_false(game.pause_menu.visible)
	assert_false(get_tree().paused)

func test_shows_the_controls_of_the_device_in_use():
	await _press_pause()
	var controls = game.pause_menu.get_node("MainMenu/Columns/Controls")
	# Picked up during the pause
	var event = InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_X
	event.pressed = true
	Input.parse_input_event(event)
	await next_frame()
	await next_frame()
	assert_true(controls.get_node("Controller").is_visible_in_tree())
	assert_false(controls.get_node("Mouse").visible)
	InputMode.use_touch()
	await next_frame()
	await next_frame()
	assert_false(controls.visible, "the touch controls are already on screen")

func test_does_not_open_over_the_upgrade_menu():
	var ship = game.world.civilians().filter(ShipCatalog.is_upgradable)[0]
	Events.selected_ship_changed.emit(ship)
	await _send("upgrade", true)
	assert_true(get_tree().paused, "the upgrade menu pauses the game")
	assert_eq(TouchControls._layout_for_scene(), TouchControls.Layout.NONE, "its buttons get the touches")
	await _press_pause()
	assert_false(game.pause_menu.visible, "it only closes the upgrade menu")
	assert_false(get_tree().paused, "the game goes on")
	assert_eq(TouchControls._layout_for_scene(), TouchControls.Layout.GAME)
	await _press_pause()
	assert_true(game.pause_menu.visible)

func test_does_not_resume_the_game_during_the_warp():
	_press_pause_during_the_warp()
	await game._level_change()
	assert_true(_pressed_during_the_warp)
	assert_false(get_tree().paused, "the game goes on in the next sector")

var _pressed_during_the_warp = false

func _press_pause_during_the_warp():
	await next_frame()
	assert_true(get_tree().paused, "the warp screen pauses the game")
	await _press_pause()
	assert_false(game.pause_menu.visible)
	await _press_pause()
	assert_true(get_tree().paused, "still paused")
	_pressed_during_the_warp = true
