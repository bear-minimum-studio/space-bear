@tool
extends Node2D
class_name TouchStick

## A floating on-screen joystick: it appears where its finger lands, and goes back to its place
## in the scene once released. It feeds the same actions as the stick of a controller.

## The actions fed by the stick: left, right, up, down
@export var actions: Array[StringName] = []
## Action held while the stick is pushed far enough, if any
@export var push_action: StringName
@export_range(0.0, 1.0, 0.05) var push_threshold = 0.4
## Below this, the stick reads as centered
@export_range(0.0, 1.0, 0.05) var dead_zone = 0.15

@export_group("Look")
@export var radius = 30.0:
	set(value):
		radius = value
		queue_redraw()
@export var knob_radius = 11.0:
	set(value):
		knob_radius = value
		queue_redraw()
@export_range(0.0, 1.0, 0.05) var idle_alpha = 0.25:
	set(value):
		idle_alpha = value
		queue_redraw()
@export_range(0.0, 1.0, 0.05) var active_alpha = 0.6

## The finger holding the stick, -1 for none
var finger = -1
var _knob = Vector2.ZERO
var _value = Vector2.ZERO

@onready var _rest = position

func is_held() -> bool:
	return finger != -1

func grab(new_finger: int, at: Vector2):
	if is_held():
		return
	finger = new_finger
	position = at
	move_to(at)

func move_to(at: Vector2):
	_knob = (at - position).limit_length(radius)
	_value = _knob / radius
	if _value.length() < dead_zone:
		_value = Vector2.ZERO
	apply()

func release():
	finger = -1
	position = _rest
	_knob = Vector2.ZERO
	_value = Vector2.ZERO
	apply()

## Feeds the actions with what the stick says
func apply():
	point(_value)
	if push_action:
		_set_strength(push_action, 1.0 if _value.length() >= push_threshold else 0.0)
	queue_redraw()

## Feeds the direction to the actions, whatever the stick says, until the next apply()
func point(direction: Vector2):
	_set_strength(actions[0], -direction.x)
	_set_strength(actions[1], direction.x)
	_set_strength(actions[2], -direction.y)
	_set_strength(actions[3], direction.y)

func _set_strength(action: StringName, strength: float):
	if strength > 0.0:
		Input.action_press(action, strength)
	elif Input.is_action_pressed(action):
		Input.action_release(action)

func _draw():
	var color = Color(Color.WHITE, active_alpha if is_held() else idle_alpha)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 48, color, 1.5)
	draw_circle(_knob, knob_radius, color)
