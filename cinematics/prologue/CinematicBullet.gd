extends Sprite2D
class_name CinematicBullet

## A shot of a cinematic: flies straight and blows up on the first of its targets it touches.
## One that touches nothing fades away at the end of its range.

## The ship the shot blew up on
signal struck(ship: CinematicShip)

## Size of the explosion on the ship it touches
@export var impact_scale = 0.3
## The shot fades over this last part of its range
@export var fade_distance = 100.0

var velocity = Vector2.ZERO
var max_distance = 0.0
var targets: Array[CinematicShip] = []

var _travelled = 0.0

func _process(delta):
	var from = global_position
	position += velocity * delta
	_travelled += velocity.length() * delta

	for ship in _targets_left():
		var impact = ship.touched_at(from, global_position)
		if impact.is_finite():
			ship.hit()
			CinematicFx.explode(get_parent(), get_parent().to_local(impact), impact_scale)
			struck.emit(ship)
			queue_free()
			return

	self_modulate.a = clampf((max_distance - _travelled) / fade_distance, 0.0, 1.0)
	if _travelled >= max_distance:
		queue_free()

## Ships can be gone since the shot was fired
func _targets_left() -> Array:
	return targets.filter(func(ship): return is_instance_valid(ship) and ship.is_visible_in_tree())
