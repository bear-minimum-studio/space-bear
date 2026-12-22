extends TestCase

## The upgrade wheel offers what the fleet can afford when it opens

var handler: Control
var ship: AbstractCivilianShip

func before_each():
	FlockResources.reset()
	handler = load("res://ships/upgrades/ShipUpgradeHandler.tscn").instantiate()
	handler.get_node("WheelDisplayer/SelectionWheel").hide()
	add_child(handler)
	ship = load("res://ships/civilians/CivilianShip.tscn").instantiate()
	add_child(ship)

func after_each():
	await _send_upgrade(false)
	get_tree().paused = false
	handler.free()
	ship.free()
	FlockResources.reset()

func _send_upgrade(pressed: bool):
	var event = InputEventAction.new()
	event.action = "upgrade"
	event.pressed = pressed
	Input.parse_input_event(event)
	await next_frame()

func _wheel() -> Control:
	return handler.get_node("WheelDisplayer/SelectionWheel")

func test_ore_earned_while_the_ship_is_selected_counts():
	Events.selected_ship_changed.emit(ship)
	FlockResources.earn_resources(1000)
	await _send_upgrade(true)
	assert_true(_wheel().visible, "the wheel is open")
	assert_true(_wheel().elements.size() > 0)
	for element in _wheel().elements:
		assert_true(element.is_selectable, "%s is affordable" % element.parameters.ship_name)

func test_nothing_is_affordable_without_ore():
	Events.selected_ship_changed.emit(ship)
	await _send_upgrade(true)
	assert_true(_wheel().visible)
	assert_false(_wheel().elements.any(func(element): return element.is_selectable))

func test_the_wheel_stays_closed_without_an_upgradable_ship():
	await _send_upgrade(true)
	assert_false(_wheel().visible, "no ship selected")
	await _send_upgrade(false)
	Events.selected_ship_changed.emit(ship)
	ship.enter_wormhole()
	await _send_upgrade(true)
	assert_false(_wheel().visible, "the ship is going through the wormhole")
