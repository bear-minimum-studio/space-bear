extends Node

const MOUSE = 0
const CONTROLLER = 1
## On-screen joysticks: they feed the same actions as a controller
const TOUCH = 2

var source = MOUSE:
	set(value):
		source = value
		if value == MOUSE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func is_mouse() -> bool:
	return source == MOUSE

func is_controller() -> bool:
	return source == CONTROLLER

func is_touch() -> bool:
	return source == TOUCH

## Controller and touch both aim with a stick rather than a pointer
func aims_with_stick() -> bool:
	return source != MOUSE

func use_mouse():
	source = MOUSE

func use_controller():
	source = CONTROLLER

func use_touch():
	source = TOUCH

func _input(event):
	if event is InputEventScreenTouch:
		if not is_touch():
			use_touch()
		return
	if not is_mouse():
		# Touches also send emulated mouse events, which must not switch back to mouse
		var real_mouse_motion = event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION
		if real_mouse_motion or event is InputEventKey:
			use_mouse()
	if not is_controller():
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			use_controller()
