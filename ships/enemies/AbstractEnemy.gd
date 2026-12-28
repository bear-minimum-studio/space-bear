extends AbstractShip

@export_category("Enemy properties")
@export var kill_bonus = 5
## The enemy stays at this ratio of its turret range from its target
@export_range(0.0,2.0,0.05,"or_greater") var proximity_ratio = 0.7

## The elite enemies come late, when few ships are left to upgrade: they give that share of the ore
const ELITE_ORE = 0.6

func _ready():
	super._ready()
	if not turrets.all().is_empty():
		behavior.distance_to_target = proximity_ratio * turrets.all()[0].turret_range

## An elite version of the enemy: that many times sturdier, its shield too, and faster to shoot by half as much.
## Before it enters the tree.
func strengthen(strength: float):
	if strength <= 1.0:
		return
	kill_bonus = maxi(1, roundi(kill_bonus * ELITE_ORE))
	var health: HealthSystem = $HealthSystem
	health.max_health = roundi(health.max_health * strength)
	for child in get_children():
		if child is Shield:
			child.max_health = roundi(child.max_health * strength)
	for turret in $Turrets.all():
		turret.shots_per_second *= 1.0 + (strength - 1.0) / 2.0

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
