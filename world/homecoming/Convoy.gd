extends Node2D
class_name Convoy

## Another fleet of bears, flying straight ahead, the way it faces. Only a decor: made of CinematicShips.

@export var speed = 80.0

func _physics_process(delta):
	position += Vector2.from_angle(rotation) * speed * delta
