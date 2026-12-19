extends TestCase

## The hint to open the upgrade wheel only shows on an outlined ship

const UpgradeHint = preload("res://upgrades/ui/upgrade-hint/UpgradeHint.gd")

var hint: Label
var ship: AbstractCivilianShip

func before_each():
	UpgradeHint._player_knows_how_to_upgrade = false
	FlockResources.reset()
	hint = load("res://upgrades/ui/upgrade-hint/UpgradeHint.tscn").instantiate()
	add_child(hint)
	ship = load("res://npc/civilians/CivilianShip.tscn").instantiate()
	add_child(ship)

func after_each():
	Events.selected_ship_changed.emit(null)
	hint.free()
	ship.free()
	FlockResources.reset()

func _shown() -> bool:
	return hint.self_modulate.a > 0.5

func _wait():
	await get_tree().create_timer(UpgradeHint.FADE_DURATION + 0.1).timeout

func test_shows_on_an_outlined_ship():
	ship.select()
	Events.selected_ship_changed.emit(ship)
	await _wait()
	assert_true(_shown(), "the hint shows")

func test_hides_once_the_outline_is_gone():
	ship.select()
	Events.selected_ship_changed.emit(ship)
	await _wait()
	ship.unselect()
	await _wait()
	assert_false(_shown(), "no outline, no hint")

func test_shows_even_without_the_ore():
	ship.select()
	Events.selected_ship_changed.emit(ship)
	await _wait()
	assert_true(_shown(), "the wheel shows the prices")

func test_hidden_once_the_wheel_has_been_opened():
	Events.opening_ship_upgrades.emit(ship)
	ship.select()
	Events.selected_ship_changed.emit(ship)
	await _wait()
	assert_false(_shown(), "the player knows how to upgrade")
