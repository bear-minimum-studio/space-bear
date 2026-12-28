extends TestCase

## The upgrade menu: one press opens it, it offers what the fleet can afford, shows it on the ship, and buys it

const M = ShipCatalog.ShipModels

var fleet: Node2D
var handler: Control
var menu: UpgradeMenu
var ship: AbstractCivilianShip
var upgraded: Array = []

func before_each():
	FlockResources.reset()
	InputMode.use_mouse()
	upgraded = []
	Events.ship_upgraded.connect(_on_ship_upgraded)
	handler = load("res://ships/upgrades/ShipUpgradeHandler.tscn").instantiate()
	add_child(handler)
	menu = handler.menu
	fleet = Node2D.new()
	add_child(fleet)
	ship = _spawn("CivilianShip")

func after_each():
	Events.ship_upgraded.disconnect(_on_ship_upgraded)
	get_tree().paused = false
	handler.free()
	fleet.free()
	InputMode.use_mouse()
	FlockResources.reset()

func _on_ship_upgraded(new_ship):
	upgraded.append(new_ship)

func _spawn(ship_name: String) -> AbstractCivilianShip:
	var new_ship = load("res://ships/civilians/%s.tscn" % ship_name).instantiate()
	fleet.add_child(new_ship)
	return new_ship

func _press(action: String):
	for pressed in [true, false]:
		var event = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await next_frame()
		await next_frame()

func _open(ore: int, on := ship):
	FlockResources.earn_resources(ore)
	Events.selected_ship_changed.emit(on)
	await _press("upgrade")

func _options() -> Array:
	return menu.options.get_children()

func test_one_press_opens_the_menu_and_pauses_the_game():
	await _open(1000)
	assert_true(menu.visible, "still open once the button is released")
	assert_true(get_tree().paused)
	assert_eq(_options().size(), 3)
	assert_eq(menu.selected, _options()[0])
	for option in _options():
		assert_true(option.affordable, "%s is affordable" % option.upgrade.display_name)

func test_the_menu_stays_closed_without_an_upgradable_ship():
	await _press("upgrade")
	assert_false(menu.visible, "no ship selected")
	Events.selected_ship_changed.emit(ship)
	ship.take_out_of_play()
	await _press("upgrade")
	assert_false(menu.visible, "the ship is going through the wormhole")
	assert_false(get_tree().paused)

func test_the_menu_stays_closed_while_the_game_is_paused():
	get_tree().paused = true
	await _open(1000)
	assert_false(menu.visible)

func test_the_selection_goes_around_the_list():
	await _open(1000)
	await _press("ui_down")
	assert_eq(menu.selected.get_index(), 1)
	await _press("go_down")
	assert_eq(menu.selected.get_index(), 2, "with the stick too")
	await _press("ui_down")
	assert_eq(menu.selected.get_index(), 0)
	await _press("ui_up")
	assert_eq(menu.selected.get_index(), 2)
	assert_eq(_options().filter(func(option): return option.button_pressed), [menu.selected])

func test_ok_buys_the_selected_upgrade():
	await _open(100)
	await _press("ui_down")
	var upgrade = menu.selected.upgrade
	await _press("ui_accept")
	assert_false(menu.visible)
	assert_false(get_tree().paused)
	assert_eq(FlockResources.get_resources(), 100 - upgrade.price)
	assert_eq(upgraded.map(func(new_ship): return new_ship.ship_model), [upgrade.ship_model])

func test_leaving_the_menu_buys_nothing():
	for action in ["ui_cancel", "pause", "upgrade"]:
		await _open(100)
		assert_true(menu.visible)
		await _press(action)
		assert_false(menu.visible, action)
		assert_false(get_tree().paused, action)
	assert_eq(FlockResources.get_resources(), 300)
	assert_true(upgraded.is_empty())
	assert_almost_eq(ship.modulate.a, 1.0, 0.001, "the ship is back to its look")
	assert_false(ship.get_children().any(func(node): return node is UpgradePreview))

func test_what_is_too_expensive_is_shown_but_not_sold():
	await _open(10)
	assert_eq(_options().map(func(option): return option.affordable), [true, false, true])
	await _press("ui_down")
	await _press("ui_accept")
	assert_true(menu.visible)
	assert_eq(FlockResources.get_resources(), 10)
	assert_true(upgraded.is_empty())

func test_the_first_affordable_upgrade_is_selected():
	await _open(16, _spawn("TurretShip"))
	assert_eq(menu.selected.upgrade.ship_model, M.DOUBLE_TURRET)
	await _press("ui_cancel")
	FlockResources.reset()
	await _open(32, _spawn("TransportShip"))
	assert_eq(menu.selected.upgrade.ship_model, M.SHIELD, "the only one")

func test_the_mouse_selects_and_picks():
	await _open(100)
	var option = _options()[2]
	option.mouse_entered.emit()
	assert_eq(menu.selected, option)
	option.pressed.emit()
	assert_eq(upgraded.size(), 1)

func test_a_finger_sees_the_preview_before_picking():
	await _open(100)
	InputMode.use_touch()
	var option = _options()[1]
	option.pressed.emit()
	assert_eq(menu.selected, option)
	assert_true(menu.visible, "the first touch only selects")
	option.pressed.emit()
	assert_false(menu.visible)
	assert_eq(upgraded.size(), 1)

func test_the_ship_fades_under_its_new_hull():
	await _open(100)
	var preview = handler._preview
	assert_true(preview._look.has_new_hull())
	assert_true(ship.modulate.a < 0.5)

func _change(ship_name: String, model: int) -> ShipLook:
	var from = _spawn(ship_name)
	return ShipLook.of_upgrade(from, Helpers.find_in_array(ShipCatalog.upgrades_of(from),
		func(upgrade): return upgrade.ship_model == model))

func test_only_the_new_turrets_show_when_the_hull_stays():
	var cruiser = _change("TransportShip", M.CRUISER)
	assert_false(cruiser.has_new_hull())
	assert_eq(cruiser.turrets.size(), 4)
	cruiser.free()

## The turrets of the ship may aim anywhere
func test_the_turrets_already_there_are_not_shown():
	var from = _spawn("CruiserShip")
	for turret in from.get_node("Turrets").get_children():
		turret.rotation = 2.0
	var second_level = ShipLook.of_upgrade(from, ShipCatalog.upgrades_of(from)[0])
	assert_eq(second_level.turrets.size(), 1)
	assert_eq(second_level.get_child_count(), 1)
	second_level.free()

func test_a_larger_shield_shows():
	var look = _change("ShieldShip", M.SHIELD_2)
	assert_eq(look.shields.size(), 1)
	assert_eq(look.get_child_count(), 1)
	look.free()

func test_every_upgrade_has_an_icon():
	var elements = ShipCatalog.catalog.ships + ShipCatalog.catalog.transport_upgrades
	while not elements.is_empty():
		var element = elements.pop_back()
		elements.append_array(element.upgrades)
		var look = ShipLook.of_scene(element.scene)
		assert_true(look.has_new_hull(), element.display_name)
		assert_true(look.bounds().has_area(), element.display_name)
		look.free()

func test_the_buttons_of_the_controller():
	for expected in [[JOY_BUTTON_A, "ui_accept"], [JOY_BUTTON_B, "ui_cancel"], [JOY_BUTTON_RIGHT_SHOULDER, "upgrade"]]:
		var event = InputEventJoypadButton.new()
		event.button_index = expected[0]
		event.pressed = true
		assert_true(event.is_action_pressed(expected[1]), expected[1])

func _press_space():
	for pressed in [true, false]:
		var event = InputEventKey.new()
		event.keycode = KEY_SPACE
		event.physical_keycode = KEY_SPACE
		event.pressed = pressed
		Input.parse_input_event(event)
		await next_frame()
		await next_frame()

## The same key opens the menu and is its OK
func test_space_opens_the_menu_then_buys():
	FlockResources.earn_resources(100)
	Events.selected_ship_changed.emit(ship)
	await _press_space()
	assert_true(menu.visible, "the press that opens it does not pick")
	assert_true(upgraded.is_empty())
	await _press_space()
	assert_false(menu.visible, "the press that picks does not open it again")
	assert_eq(upgraded.size(), 1)

func test_the_keys_of_the_keyboard_and_mouse():
	for expected in [[KEY_SPACE, "upgrade"], [KEY_SHIFT, "brake"]]:
		var event = InputEventKey.new()
		event.physical_keycode = expected[0]
		event.pressed = true
		for action in ["upgrade", "brake"]:
			assert_eq(event.is_action_pressed(action), action == expected[1], action)
	var click = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	assert_true(click.is_action_pressed("fire"))

func test_the_hole_of_the_shade_is_where_the_camera_puts_the_ship():
	var camera = GameCamera.new()
	var shade: Control = menu.get_node("Shade")
	assert_eq(shade.get_rect().get_center().round(), (camera.upgrade_screen_place * menu.size).round())
	assert_eq(shade.size.x, shade.size.y, "a round hole")
	camera.free()

func test_every_name_and_description_fits_in_its_line():
	var elements = ShipCatalog.catalog.ships + ShipCatalog.catalog.transport_upgrades + ShipCatalog.catalog.mother_ship_upgrades
	while not elements.is_empty():
		var element = elements.pop_back()
		elements.append_array(element.upgrades)
		var option: UpgradeOption = menu.option_scene.instantiate()
		menu.options.add_child(option)
		option.setup(element, false)
		await next_frame()
		# Its margins
		var room = option.custom_minimum_size.x - 12.0
		assert_true(option.content.get_combined_minimum_size().x <= room, element.display_name)
		option.free()

func test_the_menu_opens_without_showing_its_end_first():
	Events.selected_ship_changed.emit(ship)
	handler._open()
	assert_true(menu.visible)
	# Right away: a frame can be drawn before the animation is processed
	assert_almost_eq(menu.modulate.a, 0.0, 0.01, "transparent at first")
