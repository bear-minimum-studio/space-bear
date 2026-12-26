extends AbstractCivilianShip

class_name MotherShip

## Its upgrades: the module of the level it has reached in each branch of the catalog (the shield, the guns).
## The branches are independent: it can go to the end of all of them.
var modules: Dictionary[ShipCatalogResourceElement, MotherShipModule] = {}

## The next level of each branch
func next_upgrades() -> Array[ShipCatalogResourceElement]:
	var next: Array[ShipCatalogResourceElement] = []
	for first_level in ShipCatalog.catalog.mother_ship_upgrades:
		next.append_array(_next_levels(first_level))
	return next

func _next_levels(first_level: ShipCatalogResourceElement) -> Array[ShipCatalogResourceElement]:
	var level = first_level
	while level != null:
		if level in modules:
			return level.upgrades
		level = null if level.upgrades.is_empty() else level.upgrades[0]
	return [first_level]

## The other ships are replaced by their upgrade. This one leads the fleet: it stays, and gets a module,
## in place of the one of the level before.
func upgrade(ship_upgrade: ShipCatalogResourceElement):
	for level in modules.keys():
		if ship_upgrade in level.upgrades:
			modules[level].queue_free()
			modules.erase(level)
	var module: MotherShipModule = ship_upgrade.scene.instantiate()
	modules[ship_upgrade] = module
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
	for module in modules.values():
		module.visible = false


func _on_shield_shield_hp_changed(shield_hp, shield_max_hp, difference):
	Events.mothership_shield_hp_changed.emit(shield_hp, shield_max_hp, difference)
