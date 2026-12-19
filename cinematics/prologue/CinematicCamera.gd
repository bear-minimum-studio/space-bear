extends Camera2D
class_name CinematicCamera

## Glides toward its target, which the cinematic's animation moves around:
## animating the target rather than the camera keeps the camera smooth when its
## target jumps from one shot to the next. Shakes on demand.

@export var target: Node2D
@export var follow_speed = 2.5
@export var shake_decay = 30.0

var _shake = 0.0

func _ready():
	if target:
		position = target.global_position

func _process(delta):
	if target:
		position = position.lerp(target.global_position, 1.0 - exp(-follow_speed * delta))
	_shake = move_toward(_shake, 0.0, shake_decay * delta)
	offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake

func shake(amount: float):
	_shake = maxf(_shake, amount)
