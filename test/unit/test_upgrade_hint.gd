extends TestCase

## The hint to open the upgrade wheel only shows under an outlined ship

const UpgradeHint = preload("res://ships/upgrades/ui/upgrade-hint/UpgradeHint.gd")

var hint: Label
var ship: AbstractCivilianShip

func before_each():
	UpgradeHint._player_knows_how_to_upgrade = false
	FlockResources.reset()
	ship = load("res://ships/civilians/CivilianShip.tscn").instantiate()
	add_child(ship)
	hint = ship.get_node("UI/UpgradeHint")

func after_each():
	ship.free()
	FlockResources.reset()

func _shown() -> bool:
	return hint.self_modulate.a > 0.5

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

func test_shows_even_without_the_ore():
	ship.select()
	await _wait()
	assert_true(_shown(), "the wheel shows the prices")

func test_hidden_once_the_wheel_has_been_opened():
	Events.opening_ship_upgrades.emit(ship)
	ship.select()
	await _wait()
	assert_false(_shown(), "the player knows how to upgrade")
