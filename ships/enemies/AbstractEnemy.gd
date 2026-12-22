extends AbstractShip

@export_category("Enemy properties")
@export var kill_bonus = 5
## The enemy stays at this ratio of its turret range from its target
@export_range(0.0,2.0,0.05,"or_greater") var proximity_ratio = 0.7

@onready var health_system = $HealthSystem

func _ready():
	super._ready()
	var turrets = get_node_or_null("Turrets")
	if turrets != null and turrets.get_child_count() > 0:
		behavior.distance_to_target = proximity_ratio * turrets.get_child(0).turret_range

## The ones that bombard the fleet adapt their speed to it
func _wanted_speed() -> float:
	return behavior.flight_speed if behavior is BombardShipBehavior else speed

func _on_dead():
	super._on_dead()
	var world = WorldReference.current_world
	if world != null and not world.kills_pay:
		return
	FlockResources.earn_resources(kill_bonus)
	Effects.show_ore_gain(global_position, kill_bonus)
