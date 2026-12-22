extends Label

## Under its ship, shows how to open the upgrade wheel while the ship is selected, with its outline on,
## until the player has opened it once. Even without the ore: the wheel shows the prices.
## Every upgradable ship has its own: when the selection jumps between nearby ships,
## one hint fades out while the other fades in, instead of a single one sliding around.

const MOUSE_TEXT = "Hold right-click to upgrade"
const CONTROLLER_TEXT = "Hold RB to upgrade"
const TOUCH_TEXT = "Tap the upgrade button"
const FADE_DURATION = 0.2
## Gap between the ship's health bar and the hint, in world units
const GAP_BELOW = 4.0

@export var ship: AbstractCivilianShip
## The hint sits right under it
@export var below: Control

## Static so the hint doesn't come back after a restart in the same session
static var _player_knows_how_to_upgrade = false

var _fade_tween: Tween
var _shown = false

func _ready():
	self_modulate.a = 0.0
	if below:
		position.y = below.position.y + below.size.y + GAP_BELOW
	Events.opening_ship_upgrades.connect(_on_opening_ship_upgrades)

func _on_opening_ship_upgrades(_ship):
	_player_knows_how_to_upgrade = true
	_fade(false)

func _process(_delta):
	if _player_knows_how_to_upgrade:
		if not _shown:
			set_process(false)
		return

	if ship.selected and ship.can_be_upgraded():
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
