@icon("res://components/health/health_icon.svg")
class_name HealthSystem
extends Node2D

@export var hurtable_body: CollisionObject2D
@export var healable = false

@export_range(1, 200, 1, "or_greater") var max_health = 1:
	set(new_max_health):
		# If max_health initialization is done after ready,
		# we need to synchronize health and max health
		if health == max_health:
			health = new_max_health

		max_health = new_max_health

@onready var health = max_health

@export var should_free_on_death = true
## Hits are ignored, for instance while the ship goes through a wormhole
var invulnerable = false

const COLLISION_LAYER = 8

signal hp_changed
signal dead

func on_hit(amount: int):
	var previous_health = health

	if health <= 0:
		# already dead
		return
	if invulnerable:
		return
	
	if health > 0:
		health -= amount
	_on_health_change(previous_health)

	if health <= 0:
		dead.emit()
		if should_free_on_death:
			get_parent().queue_free()

func heal_to_max():
	var previous_health = health
	health = max_health
	_on_health_change(previous_health)

static func hit_health_system(node: Node2D, amount: int):
	var health_system = node.find_child('HealthSystem')
	if health_system != null:
		health_system.on_hit(amount)

static func heal_health_system(node: Node2D, amount: int):
	var health_system = node.find_child('HealthSystem')
	if health_system != null:
		health_system.heal(amount)

func heal(amount: int):
	var previous_health = health
	health += amount
	if health > max_health:
		health = max_health
	_on_health_change(previous_health)

func _on_health_change(previous_health: int):
	var difference = health - previous_health
	hp_changed.emit(health, max_health, difference)
	
	if hurtable_body != null and healable:
		if health != max_health:
			hurtable_body.set_collision_layer_value(COLLISION_LAYER, true)
		else:
			hurtable_body.set_collision_layer_value(COLLISION_LAYER, false)

func is_full_hp():
	return not is_hurt()

func is_hurt():
	return health < max_health

static func get_health_system(node: Node2D):
	return node.find_child('HealthSystem')
