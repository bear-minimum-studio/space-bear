extends Label

## Shows how to open the upgrade wheel while a ship that the fleet can afford to upgrade
## is selected, with its outline on, until the player has opened it once.
## It stays at a fixed spot on screen: following the selected ship jitters,
## since the selection keeps jumping between nearby ships.

const MOUSE_TEXT = "Hold right-click to upgrade"
const CONTROLLER_TEXT = "Hold RB to upgrade"
const TOUCH_TEXT = "Tap the upgrade button"
const FADE_DURATION = 0.2

## Static so the hint doesn't come back after a restart in the same session
static var _player_knows_how_to_upgrade = false

var _selected_ship: Node2D
var _fade_tween: Tween
var _shown = false

func _ready():
	# Its own fade is on self_modulate: the game fades modulate in and out with the HUD
	self_modulate.a = 0.0
	Events.selected_ship_changed.connect(_on_selected_ship_changed)
	Events.opening_ship_upgrades.connect(_on_opening_ship_upgrades)

func _on_selected_ship_changed(ship):
	_selected_ship = ship if ship != null and ship.get("is_ship_upgradable") == true else null

## The selected ship shows its outline, and the fleet has enough ore for one of its upgrades
func _can_upgrade_outlined_ship() -> bool:
	return is_instance_valid(_selected_ship) and _selected_ship.get("selected") == true \
		and ShipCatalog.can_afford_an_upgrade(_selected_ship)

func _on_opening_ship_upgrades(_ship):
	_player_knows_how_to_upgrade = true
	_fade(false)

func _process(_delta):
	if _player_knows_how_to_upgrade:
		return

	if _can_upgrade_outlined_ship():
		text = _hint_text()
		_fade(true)
	else:
		_fade(false)

func _fade(show_hint: bool):
	if show_hint == _shown:
		return
	_shown = show_hint
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "self_modulate:a", 1.0 if show_hint else 0.0, FADE_DURATION)

func _hint_text() -> String:
	if InputMode.is_touch():
		return TOUCH_TEXT
	return CONTROLLER_TEXT if InputMode.is_controller() else MOUSE_TEXT
