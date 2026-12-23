extends TestCase

## The on-screen controls feed the actions of a controller

func before_each():
	# The layout normally follows the current scene
	TouchControls.set_process(false)
	TouchControls._set_layout(TouchControls.Layout.GAME)

func after_each():
	TouchControls._set_layout(TouchControls.Layout.NONE)
	TouchControls.set_process(true)

func _touch(finger: int, at: Vector2, pressed: bool):
	var event = InputEventScreenTouch.new()
	event.index = finger
	event.position = at
	event.pressed = pressed
	TouchControls._on_touch(event)

func _drag(finger: int, at: Vector2):
	var event = InputEventScreenDrag.new()
	event.index = finger
	event.position = at
	TouchControls._on_drag(event)

func test_the_left_stick_moves_and_goes_back_to_its_place():
	var stick = TouchControls.move_stick
	var rest = stick.position
	_touch(0, Vector2(100, 200), true)
	assert_eq(stick.position, Vector2(100, 200), "it appears under the finger")
	assert_eq(Input.get_action_strength("go_right"), 0.0)
	_drag(0, Vector2(115, 200))
	assert_almost_eq(Input.get_action_strength("go_right"), 0.5, 0.01)
	_drag(0, Vector2(0, 200))
	assert_almost_eq(Input.get_action_strength("go_left"), 1.0, 0.01)
	assert_eq(Input.get_action_strength("go_right"), 0.0)
	_touch(0, Vector2(0, 200), false)
	assert_eq(Input.get_action_strength("go_left"), 0.0)
	assert_eq(stick.position, rest)

func test_the_right_stick_fires_when_pushed_far_enough():
	_touch(0, Vector2(100, 200), true)
	_touch(1, Vector2(350, 200), true)
	_drag(1, Vector2(350, 194))
	assert_true(Input.is_action_pressed("look_up"))
	assert_false(Input.is_action_pressed("fire"), "only aims")
	_drag(1, Vector2(350, 175))
	assert_true(Input.is_action_pressed("fire"))
	assert_false(Input.is_action_pressed("go_up"), "each finger has its stick")
	_touch(1, Vector2(350, 175), false)
	assert_false(Input.is_action_pressed("fire"))
	assert_true(TouchControls.move_stick.is_held())

func test_the_button_holds_the_upgrade_action():
	var at = TouchControls.button.position + Vector2(20, 0)
	_touch(0, at, true)
	Input.flush_buffered_events()
	assert_true(Input.is_action_pressed("upgrade"))
	assert_false(TouchControls.aim_stick.is_held(), "the button is not the stick")
	TouchControls._button_press_msec -= 1000
	_touch(0, at, false)
	Input.flush_buffered_events()
	assert_false(Input.is_action_pressed("upgrade"))

func test_the_cinematic_only_has_the_skip_button():
	TouchControls._set_layout(TouchControls.Layout.CINEMATIC)
	assert_true(TouchControls.visible)
	assert_false(TouchControls.sticks.visible)
	assert_true(TouchControls.skip_icon.visible)
	assert_false(TouchControls.upgrade_icon.visible)

## Whatever the scene the game starts from: a link can open a sector right away
func test_the_sector_presets_have_the_sticks_too():
	for sector in range(2, 7):
		var preset = load("res://test/sectors/Sector%d.tscn" % sector).instantiate()
		assert_true(preset.is_in_group(Groups.GAME), "sector %d" % sector)
		preset.free()

func test_the_sticks_are_gone_once_the_run_is_over():
	TouchControls._set_layout(TouchControls.Layout.END)
	assert_false(TouchControls.sticks.visible)
	_touch(0, Vector2(350, 200), true)
	assert_false(TouchControls.aim_stick.is_held())
	_touch(0, Vector2(350, 200), false)
