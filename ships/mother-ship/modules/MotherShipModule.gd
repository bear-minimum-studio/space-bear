extends Node2D
class_name MotherShipModule

## An upgrade of the mothership, mounted on it: the mothership itself stays, with its damage, and the fleet
## that follows it. Each level of each branch is a scene (see ShipCatalog.tres), tuned in the inspector.
## A module replaces the one of the level before in its branch.

@export_group("Shield")
## The shield of the mothership becomes that strong. 0: it stays as it is
@export_range(0, 1000, 10, "or_greater") var shield_max_health = 0
@export_range(50.0, 500.0, 5.0) var shield_size = 150.0
@export_range(1.0, 30.0) var shield_recharge_delay = 5.0

@onready var turrets: Node2D = get_node_or_null("Turrets")

## Once in the tree, on the mothership
func install(mother_ship: MotherShip):
	if shield_max_health > 0:
		_strengthen(mother_ship.get_node("Shield"))
	if turrets != null:
		for turret in turrets.get_children():
			turret.init(mother_ship)

func _strengthen(shield: Shield):
	shield.recharge_delay_seconds = shield_recharge_delay
	shield.shield_size = shield_size
	shield.max_health = shield_max_health
	# A broken one comes back on its own
	var health: HealthSystem = shield.health_system
	health.heal_to_max()
	# A full one stays full without a signal: the HUD must know its new size
	shield.shield_hp_changed.emit(health.health, health.max_health, 0)
