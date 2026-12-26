extends Node2D
class_name MotherShipModule

## An upgrade of the mothership, mounted on it: the mothership itself stays, with its damage, and the fleet
## that follows it. Each level of each branch is a scene (see ShipCatalog.tres), tuned in the inspector.
## A module replaces the one of the level before.

@export_group("Shield")
## The shield of the mothership becomes that strong. 0: it stays as it is
@export_range(0, 1000, 10, "or_greater") var shield_max_health = 0
@export_range(50.0, 500.0, 5.0) var shield_size = 150.0
@export_range(1.0, 30.0) var shield_recharge_delay = 5.0

@export_group("Hull repair")
## Health given back each time RepairTimer rings, in the modules that have one
@export_range(0, 100) var repair_amount = 0
## Seconds without a hit, on the hull or the shield, before the repair starts
@export_range(0.0, 30.0, 0.5) var repair_delay = 6.0

@onready var turrets: Node2D = get_node_or_null("Turrets")
## Rings at each repair. A hit makes it wait for repair_delay instead.
@onready var repair_timer: Timer = get_node_or_null("RepairTimer")
@onready var _repair_period = repair_timer.wait_time if repair_timer != null else 0.0

var _hull: HealthSystem

## Once in the tree, on the mothership
func install(mother_ship: MotherShip):
	_hull = mother_ship.get_node("HealthSystem")
	var shield: Shield = mother_ship.get_node("Shield")
	if shield_max_health > 0:
		_strengthen(shield)
	if turrets != null:
		for turret in turrets.get_children():
			turret.init(mother_ship)
	if repair_timer != null:
		_hull.hp_changed.connect(_on_hp_changed)
		shield.shield_hp_changed.connect(_on_hp_changed)

func _strengthen(shield: Shield):
	shield.recharge_delay_seconds = shield_recharge_delay
	shield.shield_size = shield_size
	shield.max_health = shield_max_health
	# A broken one comes back on its own
	var health: HealthSystem = shield.health_system
	health.heal_to_max()
	# A full one stays full without a signal: the HUD must know its new size
	shield.shield_hp_changed.emit(health.health, health.max_health, 0)

func _on_hp_changed(_health, _max_health, difference):
	if difference < 0:
		repair_timer.start(maxf(repair_delay, _repair_period))

func _on_repair_timer_timeout():
	repair_timer.start(_repair_period)
	_hull.heal(repair_amount)
