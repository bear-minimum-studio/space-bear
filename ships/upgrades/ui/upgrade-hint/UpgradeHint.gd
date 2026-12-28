extends VBoxContainer

## Under its ship, shows how to open the upgrade menu while the ship is selected, with its outline on,
## as soon as the fleet has the ore for one of its upgrades, and until the player has made a first upgrade.
## Every upgradable ship has its own: when the selection jumps between nearby ships,
## one hint fades out while the other fades in, instead of a single one sliding around.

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
	modulate.a = 0.0
	if _player_knows_how_to_upgrade:
		_remove()
		return
	if below:
		position.y = below.position.y + below.size.y + GAP_BELOW
	# Out of the way of the menu. No fade: the game is paused meanwhile.
	Events.opening_ship_upgrades.connect(func(_ship): hide())
	Events.closing_ship_upgrades.connect(show)
	Events.ship_upgraded.connect(_on_ship_upgraded)

func _on_ship_upgraded(_new_ship):
	_player_knows_how_to_upgrade = true
	_remove()

## For good. Hidden at once: the menu that just closed has shown it again.
func _remove():
	hide()
	queue_free()

func _process(_delta):
	_fade(ship.selected and ShipCatalog.can_afford_an_upgrade(ship))

func _fade(show_hint: bool):
	if show_hint == _shown:
		return
	_shown = show_hint
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 1.0 if show_hint else 0.0, FADE_DURATION)
