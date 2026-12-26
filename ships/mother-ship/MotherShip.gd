extends AbstractCivilianShip

class_name MotherShip

## Its upgrade, null until it has one. The first one decides the branch for the rest of the run:
## only the next level of the same branch is offered after it (see ShipCatalog.upgrades_of).
var module: MotherShipModule = null

## The other ships are replaced by their upgrade. This one leads the fleet: it stays, and gets a module.
func upgrade(ship_upgrade: ShipCatalogResourceElement):
	if module != null:
		module.queue_free()
	module = ship_upgrade.scene.instantiate()
	ship_model = ship_upgrade.ship_model
	add_child(module)
	module.install(self)
	animate_construction()
	Events.ship_upgraded.emit(self)

func _on_health_system_hp_changed(health, max_health, difference):
	super(health, max_health, difference)
	Events.mothership_hp_changed.emit(health, max_health, difference)

func _on_dead():
	super._on_dead()
	ship.visible = false
	flammes.visible = false
	if module != null:
		module.visible = false


func _on_shield_shield_hp_changed(shield_hp, shield_max_hp, difference):
	Events.mothership_shield_hp_changed.emit(shield_hp, shield_max_hp, difference)
