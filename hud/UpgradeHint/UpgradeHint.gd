extends Label

## Shows how to open the upgrade wheel while a ship that the fleet can afford to upgrade
## is selected, until the player has opened it once.
## It stays at a fixed spot on screen: following the selected ship jitters,
## since the selection keeps jumping between nearby ships.

const MOUSE_TEXT = "Hold right-click to upgrade"
const CONTROLLER_TEXT = "Hold RB to upgrade"
const TOUCH_TEXT = "Tap the upgrade button"
const FADE_DURATION = 0.2
## Keeps the hint up when the selection briefly drops or switches ship
const HIDE_DELAY = 0.5

## Static so the hint doesn't come back after a restart in the same session
static var _player_knows_how_to_upgrade = false

var _selected_ship: Node2D
var _time_without_target = 0.0
var _fade_tween: Tween
var _shown = false

func _ready():
	modulate.a = 0.0
	Events.selected_ship_changed.connect(_on_selected_ship_changed)
	Events.opening_ship_upgrades.connect(_on_opening_ship_upgrades)

func _on_selected_ship_changed(ship):
	_selected_ship = ship if ship != null and ship.get("is_ship_upgradable") == true else null

## The fleet has enough ore for one of the selected ship's upgrades
func _can_afford_an_upgrade() -> bool:
	if not is_instance_valid(_selected_ship):
		return false
	var in_catalog = ShipCatalog.find_ship_in_tree(_selected_ship)
	var upgrades = ShipCatalog.catalog.ships if in_catalog == null else in_catalog.upgrades
	return upgrades.any(func(upgrade): return upgrade.price <= FlockResources.get_resources())

func _on_opening_ship_upgrades(_ship):
	_player_knows_how_to_upgrade = true
	_fade(false)

func _process(delta):
	if _player_knows_how_to_upgrade:
		return

	if _can_afford_an_upgrade():
		_time_without_target = 0.0
		text = _hint_text()
		_fade(true)
	else:
		_time_without_target += delta
		if _time_without_target >= HIDE_DELAY:
			_fade(false)

func _fade(show_hint: bool):
	if show_hint == _shown:
		return
	_shown = show_hint
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 1.0 if show_hint else 0.0, FADE_DURATION)

func _hint_text() -> String:
	if InputMode.is_touch():
		return TOUCH_TEXT
	return CONTROLLER_TEXT if InputMode.is_controller() else MOUSE_TEXT
