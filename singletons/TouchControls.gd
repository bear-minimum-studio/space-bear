extends CanvasLayer

## On-screen controls for touch screens (mobile web).
## They play the part of a controller: the left stick feeds the go_* actions,
## the right stick feeds the look_* actions and fires when pushed far enough,
## and the action button sends the actions the scene listens to.
## They only show up once the player touches the screen (InputMode.TOUCH).
##
## Both sticks are floating: each one appears where its finger lands,
## on its own half of the screen.

const GAME_SCENE = "res://Game.tscn"
const PROLOGUE_SCENE = "res://ui/prologue/Prologue.tscn"

enum Layout { NONE, CINEMATIC, GAME }

## Sizes and spots are in viewport pixels (480x270)
const STICK_RADIUS = 30.0
const KNOB_RADIUS = 11.0
## Below this, a stick reads as centered
const STICK_DEAD_ZONE = 0.15
## How far the aim stick must be pushed to fire
const FIRE_THRESHOLD = 0.4
## Kept above the health bars in the bottom-left corner
const MOVE_STICK_REST = Vector2(70, 165)
const AIM_STICK_REST = Vector2(405, 165)
const BUTTON_POSITION = Vector2(445, 100)
const BUTTON_RADIUS = 17.0
## The button is a bit easier to hit than it looks
const BUTTON_TOUCH_RADIUS = 26.0

const IDLE_ALPHA = 0.25
const ACTIVE_ALPHA = 0.6
const COLOR = Color(1.0, 0.85, 0.95)

class Stick:
	var actions: Array[String]
	var rest: Vector2
	var finger = -1
	var center: Vector2
	var knob: Vector2
	var value = Vector2.ZERO

	func _init(stick_actions: Array[String], rest_position: Vector2):
		actions = stick_actions
		rest = rest_position
		center = rest
		knob = rest

	func is_active() -> bool:
		return finger != -1

var _layout = Layout.NONE
var _move_stick = Stick.new(["go_left", "go_right", "go_up", "go_down"], MOVE_STICK_REST)
var _aim_stick = Stick.new(["look_left", "look_right", "look_up", "look_down"], AIM_STICK_REST)
var _button_finger = -1
var _canvas: Control

func _ready():
	layer = 100
	# Keeps working while the tree is paused, the upgrade wheel pauses it
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_controls)
	add_child(_canvas)

func _process(_delta):
	var layout = _layout_for_scene() if InputMode.is_touch() else Layout.NONE
	if layout != _layout:
		_set_layout(layout)

func _layout_for_scene() -> Layout:
	var scene = get_tree().current_scene
	if scene == null:
		# Between two scenes: keep what was there
		return _layout
	match scene.scene_file_path:
		GAME_SCENE: return Layout.GAME
		PROLOGUE_SCENE: return Layout.CINEMATIC
	return Layout.NONE

func _set_layout(layout: Layout):
	_release_everything()
	_layout = layout
	visible = layout != Layout.NONE
	# Menus are plain buttons that need touches turned into clicks.
	# In game, those clicks would fire and open the upgrade wheel on their own.
	Input.emulate_mouse_from_touch = layout == Layout.NONE
	_canvas.queue_redraw()

func _input(event):
	if _layout == Layout.NONE:
		return
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)

func _on_touch(event: InputEventScreenTouch):
	var touch_position = _canvas.make_input_local(event).position
	if event.pressed:
		if _button_finger == -1 and touch_position.distance_to(BUTTON_POSITION) <= BUTTON_TOUCH_RADIUS:
			_button_finger = event.index
			_press_button(true)
		elif _layout == Layout.CINEMATIC:
			# Tapping anywhere else moves the dialogue along
			_send_action("ui_accept", true)
			_send_action("ui_accept", false)
		elif touch_position.x < _canvas.size.x / 2:
			_grab_stick(_move_stick, event.index, touch_position)
		else:
			_grab_stick(_aim_stick, event.index, touch_position)
	else:
		if event.index == _button_finger:
			_button_finger = -1
			_press_button(false)
		elif event.index == _move_stick.finger:
			_release_stick(_move_stick)
		elif event.index == _aim_stick.finger:
			_release_stick(_aim_stick)
	_canvas.queue_redraw()

func _on_drag(event: InputEventScreenDrag):
	var touch_position = _canvas.make_input_local(event).position
	for stick in [_move_stick, _aim_stick]:
		if stick.finger == event.index:
			_move_knob(stick, touch_position)
			_canvas.queue_redraw()

func _grab_stick(stick: Stick, finger: int, touch_position: Vector2):
	if stick.is_active():
		return
	stick.finger = finger
	stick.center = touch_position
	_move_knob(stick, touch_position)

func _move_knob(stick: Stick, touch_position: Vector2):
	var offset = (touch_position - stick.center).limit_length(STICK_RADIUS)
	stick.knob = stick.center + offset
	stick.value = offset / STICK_RADIUS
	if stick.value.length() < STICK_DEAD_ZONE:
		stick.value = Vector2.ZERO
	_apply_stick(stick)

func _release_stick(stick: Stick):
	stick.finger = -1
	stick.center = stick.rest
	stick.knob = stick.rest
	stick.value = Vector2.ZERO
	_apply_stick(stick)

func _apply_stick(stick: Stick):
	_set_strength(stick.actions[0], -stick.value.x)
	_set_strength(stick.actions[1], stick.value.x)
	_set_strength(stick.actions[2], -stick.value.y)
	_set_strength(stick.actions[3], stick.value.y)
	if stick == _aim_stick:
		_set_strength("fire", 1.0 if stick.value.length() >= FIRE_THRESHOLD else 0.0)

func _set_strength(action: String, strength: float):
	if strength > 0.0:
		Input.action_press(action, strength)
	elif Input.is_action_pressed(action):
		Input.action_release(action)

func _press_button(pressed: bool):
	if _layout == Layout.CINEMATIC:
		# The prologue skips on "pause"
		if pressed:
			_send_action("pause", true)
			_send_action("pause", false)
		return
	# Held to keep the upgrade wheel open, also restarts after a game over or a won run
	_send_action("upgrade", pressed)
	_send_action("restart", pressed)

## Goes through the whole input pipeline, so that _input and _unhandled_input see it
func _send_action(action: String, pressed: bool):
	var event = InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(event)

func _release_everything():
	_release_stick(_move_stick)
	_release_stick(_aim_stick)
	if _button_finger != -1:
		_button_finger = -1
		if _layout == Layout.GAME:
			_send_action("upgrade", false)
			_send_action("restart", false)

func _draw_controls():
	if _layout == Layout.GAME:
		for stick in [_move_stick, _aim_stick]:
			_draw_stick(stick)
	var button_alpha = ACTIVE_ALPHA if _button_finger != -1 else IDLE_ALPHA + 0.1
	_canvas.draw_circle(BUTTON_POSITION, BUTTON_RADIUS, Color(COLOR, button_alpha * 0.5))
	_canvas.draw_arc(BUTTON_POSITION, BUTTON_RADIUS, 0, TAU, 32, Color(COLOR, button_alpha), 1.5)
	if _layout == Layout.CINEMATIC:
		_draw_skip_icon(Color(COLOR, button_alpha + 0.3))
	else:
		_draw_upgrade_icon(Color(COLOR, button_alpha + 0.3))

func _draw_stick(stick: Stick):
	var alpha = ACTIVE_ALPHA if stick.is_active() else IDLE_ALPHA
	_canvas.draw_arc(stick.center, STICK_RADIUS, 0, TAU, 48, Color(COLOR, alpha), 1.5)
	_canvas.draw_circle(stick.knob, KNOB_RADIUS, Color(COLOR, alpha))

## An arrow pointing up: the ship evolves
func _draw_upgrade_icon(color: Color):
	var c = BUTTON_POSITION
	_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(7, 0), c + Vector2(-7, 0)]), color)
	_canvas.draw_rect(Rect2(c + Vector2(-3, 0), Vector2(6, 7)), color)

## Two arrows pointing right: skip
func _draw_skip_icon(color: Color):
	for dx in [-6, 1]:
		var c = BUTTON_POSITION + Vector2(dx, 0)
		_canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6), c + Vector2(6, 0), c + Vector2(0, 6)]), color)
