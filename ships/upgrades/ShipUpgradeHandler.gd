extends Control

## Opens the upgrade menu for the selected ship: the game stops, the camera goes to the ship (see GameCamera),
## which shows a preview of the selected upgrade. Then buys the upgrade the player picks.

@export var preview_scene: PackedScene
## Out of the way of the menu while it is open
@export var hud: CanvasItem

@onready var menu: UpgradeMenu = $UpgradeMenu

var selected_ship
var _preview: UpgradePreview
var _initial_z_index: int

func _ready():
	Events.selected_ship_changed.connect(_on_selected_ship_changed)

func _on_selected_ship_changed(new_ship):
	selected_ship = new_ship

## Once open, the menu takes the inputs. Nothing opens over another pause.
func _input(event):
	if event.is_action_pressed("upgrade") and not get_tree().paused:
		_open()

func _open():
	if not is_instance_valid(selected_ship) or not ShipCatalog.is_upgradable(selected_ship):
		return
	get_viewport().set_input_as_handled()
	get_tree().paused = true
	_initial_z_index = selected_ship.z_index
	selected_ship.z_index = 100
	_preview = preview_scene.instantiate()
	_preview.ship = selected_ship
	selected_ship.add_child(_preview)
	_show_hud(false)
	menu.open(ShipCatalog.upgrades_of(selected_ship), FlockResources.get_resources())
	Events.opening_ship_upgrades.emit(selected_ship)

func _close():
	menu.close()
	_show_hud(true)
	_preview.remove()
	selected_ship.z_index = _initial_z_index
	get_tree().paused = false
	Events.closing_ship_upgrades.emit()

func _on_upgrade_selected(upgrade: ShipCatalogResourceElement):
	_preview.show_upgrade(upgrade)

func _on_upgrade_picked(upgrade: ShipCatalogResourceElement):
	var ship = selected_ship
	_close()
	FlockResources.spend_resource(upgrade.price)
	ship.upgrade(upgrade)

func _show_hud(shown: bool):
	if hud != null:
		hud.visible = shown
