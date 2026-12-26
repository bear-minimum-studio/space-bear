extends Node

const MOUSE = 0
const CONTROLLER = 1
## On-screen joysticks: they feed the same actions as a controller
const TOUCH = 2

## Phones and tablets have the on-screen controls right away, without waiting for the first touch
func _ready():
	# Also during the pause: its menu shows the buttons of the device in use
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web_android") or OS.has_feature("web_ios"):
		use_touch()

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

## Mouse motion this soon after a touch comes from the finger, not from a mouse
const TOUCH_MOUSE_GUARD_MSEC = 1000

var _last_touch_msec = -TOUCH_MOUSE_GUARD_MSEC

func _input(event):
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_last_touch_msec = Time.get_ticks_msec()
		if not is_touch():
			use_touch()
		return
	if not is_mouse():
		# Fingers also move the mouse: Godot emulates it from touches, and on the web
		# the browser's pointer events report fingers as mouse motion too
		var real_mouse_motion = event is InputEventMouseMotion \
			and event.device != InputEvent.DEVICE_ID_EMULATION \
			and Time.get_ticks_msec() - _last_touch_msec > TOUCH_MOUSE_GUARD_MSEC
		if real_mouse_motion or event is InputEventKey:
			use_mouse()
	if not is_controller():
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			use_controller()
