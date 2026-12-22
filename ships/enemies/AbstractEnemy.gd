extends "res://ships/AbstractShip.gd"

@export_category("Enemy properties")
@export var kill_bonus = 5
## The enemy stops at this ratio of its turret range from its target
@export_range(0.0,2.0,0.05,"or_greater") var proximity_ratio = 0.7

@onready var health_system = $HealthSystem

var bonus_resources_scene = preload("res://shared/popups/BonusResources.tscn")

func _ready():
	super._ready()
	var turrets = get_node_or_null("Turrets")
	if turrets != null and turrets.get_child_count() > 0:
		behavior.distance_to_target = proximity_ratio * turrets.get_child(0).turret_range

func _on_dead():
	super._on_dead()
	var world = WorldReference.current_world
	if world != null and not world.kills_pay:
		return
	FlockResources.earn_resources(kill_bonus)

	var bonus_resources = bonus_resources_scene.instantiate()
	bonus_resources.init(kill_bonus)
	bonus_resources.global_position = self.global_position
	WorldReference.current_world.add_child(bonus_resources)
