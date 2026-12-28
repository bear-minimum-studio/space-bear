extends "res://weapons/projectiles/bullet/Bullet.gd"
class_name Missile

## A homing missile: it leaves slowly, speeds up and turns toward its target. It cannot turn on the spot:
## a fast ship can dodge it. When its target is gone, it looks for another one.
## Slow to reload, but it hits hard, the shields above all.

## Whom it chases: the group of the enemies of whoever launched it
@export var target_group: StringName = Groups.ENEMY
## How fast it turns, in radians per second: the lower, the easier to dodge
@export_range(0.1, 10.0, 0.1, "or_greater") var turn_rate = 3.0
## Speed gained each second, until its top speed
@export_range(50.0, 2000.0, 10.0, "or_greater") var acceleration = 350.0
## Part of its top speed it leaves with
@export_range(0.0, 1.0, 0.05) var launch_speed_ratio = 0.35
## It burns out after that many seconds
@export_range(0.5, 15.0, 0.1, "or_greater") var lifetime = 4.0
## Without a target, it goes for the nearest one that close
@export_range(0.0, 2000.0, 10.0) var seek_distance = 600.0
## The damage on a shield is multiplied by that much
@export_range(1.0, 10.0, 0.5) var shield_damage_factor = 2.0

@export_group("Look")
@export var blast_flash_color = Color(1.0, 0.85, 0.55)
@export var blast_ring_color = Color(1.0, 0.6, 0.3)
@export_range(0.1, 3.0, 0.05) var blast_size = 0.6

const BURST_SCENE = preload("res://shared/explosion/ExplosionBurst.tscn")

var target: Node2D = null
var _top_speed = 0.0
var _age = 0.0
var _spent = false

@onready var trail: CPUParticles2D = $Trail

func launch(from: Vector2, angle: float, top_speed: float, missile_damage: int, missile_size: float, at: Node2D):
	target = at
	_top_speed = top_speed
	init(from, angle, Vector2.ZERO, top_speed * launch_speed_ratio, missile_damage, missile_size)

func _process(delta):
	if _spent:
		return
	_age += delta
	if _age > lifetime:
		_disable_bullet()
		queue_free()
		return

	if not _is_target(target):
		target = _find_target()
	if target != null:
		global_rotation = rotate_toward(global_rotation, global_position.angle_to_point(target.global_position), turn_rate * delta)
	var speed = move_toward(velocity.length(), _top_speed, acceleration * delta)
	velocity = Vector2.from_angle(global_rotation) * speed
	translate(velocity * delta)

## Not a ship in the middle of a wormhole, nor one that already went through
func _is_target(node) -> bool:
	return is_instance_valid(node) and not node.is_queued_for_deletion() and node.can_process() \
		and (node.is_in_group(target_group) or (mines and node.is_in_group(Groups.DRIFTING_ASTEROIDS)))

func _find_target() -> Node2D:
	var nearest = Helpers.find_nearest_node(self, get_tree().get_nodes_in_group(target_group).filter(_is_target))
	if nearest == null or global_position.distance_to(nearest.global_position) > seek_distance:
		return null
	return nearest

func _damage_to(victim: Node) -> int:
	return roundi(damage * shield_damage_factor) if victim is Shield else damage

## It blows up, whatever stopped it
func _disable_bullet():
	super()
	_spent = true
	trail.emitting = false
	var burst = BURST_SCENE.instantiate()
	burst.flash_color = blast_flash_color
	burst.ring_color = blast_ring_color
	burst.size = blast_size
	burst.position = global_position
	WorldReference.current_world.add_child(burst)
