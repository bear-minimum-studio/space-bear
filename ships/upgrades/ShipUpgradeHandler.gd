extends Control

@onready var wheel_displayer = $WheelDisplayer

var selected_ship

func _ready():
	Events.selected_ship_changed.connect(_on_selected_ship_changed)
	wheel_displayer.upgrade_selected.connect(_on_upgrade_selected)
	wheel_displayer.elements_provider = _wheel_elements

func _upgrade_selected_ship(selected_upgrade):
	if selected_upgrade == null:
		return
	if not is_instance_valid(selected_ship) or not selected_ship.can_be_upgraded():
		return
	
	var price = selected_upgrade.price
	if FlockResources.get_resources() < price:
		return
	FlockResources.spend_resource(price)
	
	if selected_ship.has_method("upgrade"):
		selected_ship.upgrade(selected_upgrade)

func _on_upgrade_selected(selected_upgrade_element):
	_upgrade_selected_ship(selected_upgrade_element.catalog_element)

func _on_selected_ship_changed(new_ship):
	selected_ship = new_ship

## What the wheel offers for the selected ship, with the ore the fleet has right now. Empty: nothing to open.
func _wheel_elements() -> Array:
	if not is_instance_valid(selected_ship) or not ShipCatalog.is_upgradable(selected_ship):
		return []
	return ShipCatalog.upgrades_of(selected_ship).map(func(upgrade):
		return {
			"parameters": {
				"cost": upgrade.price,
				"ship_name": upgrade.display_name
			},
			"is_selectable": upgrade.price <= FlockResources.get_resources(),
			"catalog_element": upgrade,
		}
	)

var _initial_z_index
func _on_wheel_displayer_opening_upgrades():
	_initial_z_index = selected_ship.z_index
	selected_ship.z_index = 100
	Events.opening_ship_upgrades.emit(selected_ship)

func _on_wheel_displayer_closing_upgrades():
	selected_ship.z_index = _initial_z_index
	_initial_z_index = null
	Events.closing_ship_upgrades.emit()
