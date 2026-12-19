@icon("res://components/health/health_icon.svg")
class_name HealthSystem
extends Node

## The health of its parent, the ship, rock or shield that gets hit.
## Weapons reach it through the static helpers, from the node they hit: it registers itself on its
## parent, so its name and its place among the parent's children don't matter.
## Read `health`, but change it with on_hit(), heal() and revive(), which keep everything in sync.

signal hp_changed(health: int, max_health: int, difference: int)
signal dead

## Where the parent keeps its health system
const META_KEY = &"health_system"

@export var hurtable_body: CollisionObject2D
## While hurt, hurtable_body is put on hurt_collision_layer, where healers look for it
@export var healable = false
@export_range(1, 32) var hurt_collision_layer: int = 8

@export_range(1, 200, 1, "or_greater") var max_health: int = 1:
	set(new_max_health):
		# A full one stays full; a lower maximum takes the health down with it.
		# Before ready, health is set from max_health anyway.
		if health == max_health or health > new_max_health:
			health = new_max_health
		max_health = new_max_health

@onready var health: int = max_health

## Frees the parent when it dies
@export var should_free_on_death = true
## Hits are ignored, for instance while the ship goes through a wormhole
var invulnerable = false

func _enter_tree():
	get_parent().set_meta(META_KEY, self)

func _exit_tree():
	if get_health_system(get_parent()) == self:
		get_parent().remove_meta(META_KEY)

func on_hit(amount: int):
	if is_dead() or invulnerable:
		return

	var previous_health = health
	health -= amount
	_on_health_change(previous_health)

	if is_dead():
		dead.emit()
		if should_free_on_death:
			get_parent().queue_free()

## Does nothing to the dead: see revive()
func heal(amount: int):
	if is_dead():
		return
	var previous_health = health
	health = mini(health + amount, max_health)
	_on_health_change(previous_health)

func heal_to_max():
	heal(max_health)

## Brings it back from death with that much health
func revive(amount: int = max_health):
	var previous_health = health
	health = clampi(amount, 1, max_health)
	_on_health_change(previous_health)

func _on_health_change(previous_health: int):
	var difference = health - previous_health
	if difference == 0:
		return
	hp_changed.emit(health, max_health, difference)

	if hurtable_body != null and healable:
		hurtable_body.set_collision_layer_value(hurt_collision_layer, is_hurt())

func is_dead() -> bool:
	return health <= 0

func is_full_hp() -> bool:
	return health >= max_health

## Alive and missing some health: a dead one is not worth healing
func is_hurt() -> bool:
	return not is_dead() and not is_full_hp()

static func get_health_system(node: Node) -> HealthSystem:
	# get_meta() can't default to null: it would complain about the missing key
	if node == null or not node.has_meta(META_KEY):
		return null
	return node.get_meta(META_KEY)

static func hit_health_system(node: Node, amount: int):
	var health_system = get_health_system(node)
	if health_system != null:
		health_system.on_hit(amount)

static func heal_health_system(node: Node, amount: int):
	var health_system = get_health_system(node)
	if health_system != null:
		health_system.heal(amount)
