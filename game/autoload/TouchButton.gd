@tool
extends Node2D
class_name TouchButton

## A round on-screen button, with one of the icons of its Icons node on it

@export var radius = 17.0:
	set(value):
		radius = value
		queue_redraw()
## A bit easier to hit than it looks
@export var touch_radius = 26.0
@export_range(0.0, 1.0, 0.05) var idle_alpha = 0.35:
	set(value):
		idle_alpha = value
		_update_look()
@export_range(0.0, 1.0, 0.05) var active_alpha = 0.6

## The finger holding the button, -1 for none
var finger = -1:
	set(value):
		finger = value
		_update_look()

@onready var icons: Node2D = $Icons

func _ready():
	_update_look()

func is_held() -> bool:
	return finger != -1

func is_hit(at: Vector2) -> bool:
	return at.distance_to(position) <= touch_radius

func show_icon(icon: Node2D):
	for other in icons.get_children():
		other.visible = other == icon

func _alpha() -> float:
	return active_alpha if is_held() else idle_alpha

func _update_look():
	if not is_node_ready():
		return
	# More visible than the button around it
	icons.modulate.a = _alpha() + 0.3
	queue_redraw()

func _draw():
	draw_circle(Vector2.ZERO, radius, Color(Color.WHITE, _alpha() * 0.5))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 32, Color(Color.WHITE, _alpha()), 1.5)
