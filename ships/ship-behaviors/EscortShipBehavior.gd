extends BombardShipBehavior
class_name EscortShipBehavior

## Stays with another enemy to support it, with a shield or a healing beam: right behind it, away from the fleet.
## It hardly moves: it only flies back to its place when it is too far from it.
## Without anyone left to support, it bombards the fleet like the others, unarmed: easy to shoot down.

## How far behind the enemy it supports: within reach of its shield or of its beam
@export_range(0.0, 400.0, 5.0) var escort_distance = 90.0
## It stays still until it is that far from its place
@export_range(0.0, 400.0, 5.0) var slack = 70.0
## It goes back that close to its place, in proportion of the slack
@export_range(0.05, 1.0, 0.05) var settle_ratio = 0.25
## How far on the side it may be, in radians, at random: several of them don't pile up
@export_range(0.0, 1.5, 0.05) var side_angle = 0.7

## Whom it supports
var ward: AbstractShip = null
var _moving = true
@onready var _angle = randf_range(-side_angle, side_angle)

func _physics_process(delta):
	var ship: AbstractShip = get_parent()
	if not _can_support(ward):
		ward = Helpers.find_nearest_node(ship, get_tree().get_nodes_in_group(Groups.ENEMY).filter(_can_support))
	if ward == null:
		super(delta)
		return

	var threat = Helpers.find_nearest_node(ward, get_tree().get_nodes_in_group(Groups.ALLY))
	var away = threat.global_position.direction_to(ward.global_position) if threat != null else Vector2.ZERO
	var place = ward.global_position + away.rotated(_angle) * escort_distance
	var off = ship.global_position.distance_to(place)
	if off > slack:
		_moving = true
	elif off < slack * settle_ratio:
		_moving = false
	flight_speed = minf(ward.velocity.length() + off, ship.speed)
	target_position = place if _moving else ship.global_position

## The ones that stay at a distance from the fleet: the vultures are too fast, and nobody escorts an escort
func _can_support(enemy) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.is_in_play() \
		and enemy.behavior is BombardShipBehavior and not enemy.behavior is EscortShipBehavior
