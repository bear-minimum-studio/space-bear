extends TestCase

## The hint to open the upgrade menu only shows under an outlined ship that the fleet has the ore to upgrade,
## until the first upgrade

const UpgradeHint = preload("res://ships/upgrades/ui/upgrade-hint/UpgradeHint.gd")

var hint: Control
var ship: AbstractCivilianShip

func before_each():
	UpgradeHint._player_knows_how_to_upgrade = false
	FlockResources.reset()
	FlockResources.earn_resources(1000)
	ship = load("res://ships/civilians/civilian-ship/CivilianShip.tscn").instantiate()
	add_child(ship)
	hint = ship.get_node("UI/UpgradeHint")

func after_each():
	InputMode.use_mouse()
	ship.free()
	FlockResources.reset()

func _shown() -> bool:
	return is_instance_valid(hint) and hint.visible and hint.modulate.a > 0.5

func _wait():
	await get_tree().create_timer(UpgradeHint.FADE_DURATION + 0.1).timeout

func test_shows_on_an_outlined_ship():
	ship.select()
	await _wait()
	assert_true(_shown(), "the hint shows")

func test_hides_once_the_outline_is_gone():
	ship.select()
	await _wait()
	ship.unselect()
	await _wait()
	assert_false(_shown(), "no outline, no hint")

func test_waits_for_the_ore():
	FlockResources.reset()
	ship.select()
	await _wait()
	assert_false(_shown(), "nothing to buy yet")
	FlockResources.earn_resources(1000)
	await _wait()
	assert_true(_shown(), "the fleet can afford an upgrade")

func test_comes_back_when_the_menu_is_left_without_an_upgrade():
	ship.select()
	await _wait()
	Events.opening_ship_upgrades.emit(ship)
	assert_false(_shown(), "out of the way of the menu")
	Events.closing_ship_upgrades.emit()
	await _wait()
	assert_true(_shown(), "still no upgrade made")

func test_gone_for_good_after_the_first_upgrade():
	ship.select()
	await _wait()
	Events.ship_upgraded.emit(ship)
	assert_false(_shown(), "the player knows how to upgrade")
	var other_ship = load("res://ships/civilians/civilian-ship/CivilianShip.tscn").instantiate()
	add_child(other_ship)
	hint = other_ship.get_node("UI/UpgradeHint")
	other_ship.select()
	await _wait()
	assert_false(_shown(), "nor under the next ships")
	other_ship.free()

func test_shows_the_button_of_the_device_in_use():
	var prompt = hint.get_node("Panel/Prompt")
	for device in ["Mouse", "Controller", "Touch"]:
		InputMode.call("use_" + device.to_lower())
		await next_frame()
		await next_frame()
		for child in prompt.get_children():
			assert_eq(child.visible, child.name == device, "%s with %s" % [child.name, device])
