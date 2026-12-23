extends CanvasLayer

## On-screen controls for touch screens (mobile web).
## They play the part of a controller: the left stick feeds the go_* actions,
## the right stick feeds the look_* actions and fires when pushed far enough,
## and the action button sends the actions the scene listens to.
## They only show up on a phone, or once the player touches the screen (InputMode.TOUCH).
##
## The upgrade wheel opens while the button is held, and the left stick picks a ship.
## A quick tap pins it open instead: touching a slice of the wheel picks that ship,
## touching its center or tapping the button again closes it.
##
## Both sticks are floating: each one appears where its finger lands,
## on its own half of the screen (see TouchStick).
## Their places, sizes and actions are set in the scene.

const PROLOGUE_SCENE = "res://cinematics/prologue/Prologue.tscn"

## END: the run is over, only the button is left, to restart
enum Layout { NONE, CINEMATIC, GAME, END }

## A press shorter than this pins the upgrade wheel open
const TAP_MSEC = 300
## Touching the wheel this close to its center picks nothing, like its own dead zone
const WHEEL_DEAD_ZONE = 25.0

var _layout = Layout.NONE
var _button_press_msec = 0
## The button press that closed a pinned wheel: its release does nothing else
var _button_closed_wheel = false
var _wheel_open = false
var _wheel_pinned = false
var _wheel_finger = -1

@onready var canvas: Control = $Canvas
@onready var sticks: Node2D = $Canvas/Sticks
@onready var move_stick: TouchStick = $Canvas/Sticks/MoveStick
@onready var aim_stick: TouchStick = $Canvas/Sticks/AimStick
@onready var button: TouchButton = $Canvas/ActionButton
## Where the button goes on the end screens, out of the way of the texts
@onready var end_button_place: Marker2D = $Canvas/EndButtonPlace
@onready var _button_place: Vector2 = button.position
@onready var upgrade_icon: Node2D = $Canvas/ActionButton/Icons/Upgrade
@onready var skip_icon: Node2D = $Canvas/ActionButton/Icons/Skip

func _ready():
	Events.opening_ship_upgrades.connect(func(_ship): _wheel_open = true)
	Events.closing_ship_upgrades.connect(_on_wheel_closed)

func _process(_delta):
	var layout = _layout_for_scene() if InputMode.is_touch() else Layout.NONE
	if layout != _layout:
		_set_layout(layout)
	if _layout == Layout.END:
		var game = _game()
		button.visible = game != null and game.can_restart()

## The game, in its own scene or in the one of a sector (test/sectors/)
func _game() -> Node:
	return get_tree().get_first_node_in_group(Groups.GAME)

func _layout_for_scene() -> Layout:
	var scene = get_tree().current_scene
	if scene == null:
		# Between two scenes: keep what was there
		return _layout
	if scene.scene_file_path == PROLOGUE_SCENE:
		return Layout.CINEMATIC
	var game = _game()
	if game == null:
		return Layout.NONE
	# Its cards are plain buttons, like a menu
	if game.route_choice.visible:
		return Layout.NONE
	return Layout.END if game.is_run_over else Layout.GAME

func _set_layout(layout: Layout):
	_release_everything()
	_layout = layout
	visible = layout != Layout.NONE
	# Menus are plain buttons that need touches turned into clicks.
	# In game, those clicks would fire and open the upgrade wheel on their own.
	Input.emulate_mouse_from_touch = layout == Layout.NONE
	sticks.visible = layout == Layout.GAME
	button.visible = layout != Layout.END
	button.position = end_button_place.position if layout == Layout.END else _button_place
	button.show_icon(upgrade_icon if layout == Layout.GAME else skip_icon)

func _input(event):
	if _layout == Layout.NONE:
		return
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)

func _on_touch(event: InputEventScreenTouch):
	var touch_position = canvas.make_input_local(event).position
	if event.pressed:
		if not button.is_held() and button.is_hit(touch_position):
			button.finger = event.index
			_press_button(true)
		elif _wheel_pinned:
			if _wheel_finger == -1:
				_wheel_finger = event.index
				_point_wheel(touch_position)
		elif _layout == Layout.CINEMATIC:
			# Tapping anywhere else moves the dialogue along
			_send_action("ui_accept", true)
			_send_action("ui_accept", false)
		elif _layout == Layout.END:
			return
		elif touch_position.x < canvas.size.x / 2:
			move_stick.grab(event.index, touch_position)
		else:
			aim_stick.grab(event.index, touch_position)
	else:
		if event.index == button.finger:
			button.finger = -1
			_press_button(false)
		elif event.index == _wheel_finger:
			_wheel_finger = -1
			_pick_on_wheel(touch_position)
		elif event.index == move_stick.finger:
			move_stick.release()
		elif event.index == aim_stick.finger:
			aim_stick.release()

func _on_drag(event: InputEventScreenDrag):
	var touch_position = canvas.make_input_local(event).position
	if event.index == _wheel_finger:
		_point_wheel(touch_position)
		return
	for stick in [move_stick, aim_stick]:
		if stick.finger == event.index:
			stick.move_to(touch_position)

func _press_button(pressed: bool):
	if _layout == Layout.CINEMATIC:
		# The prologue skips on "pause"
		if pressed:
			_send_action("pause", true)
			_send_action("pause", false)
		return
	if _layout == Layout.END:
		_send_action("restart", pressed)
		return
	if pressed:
		if _wheel_pinned:
			# Tapping the button again closes the wheel without picking anything
			_button_closed_wheel = true
			move_stick.point(Vector2.ZERO)
			_close_wheel()
			return
		_button_press_msec = Time.get_ticks_msec()
		_send_action("upgrade", true)
	elif _button_closed_wheel:
		_button_closed_wheel = false
	elif _wheel_open and Time.get_ticks_msec() - _button_press_msec < TAP_MSEC:
		# A tap: the wheel stays open until a slice is touched
		_wheel_pinned = true
	else:
		# Picks what the left stick points at, if anything
		_send_action("upgrade", false)

## The wheel's selection follows the stick actions: point them from the screen center to the finger
func _point_wheel(touch_position: Vector2):
	var offset = touch_position - canvas.size / 2
	var direction = offset.normalized() if offset.length() > WHEEL_DEAD_ZONE else Vector2.ZERO
	move_stick.point(direction)

func _pick_on_wheel(touch_position: Vector2):
	_point_wheel(touch_position)
	# The wheel reads its selection every frame: let it see the finger's last spot
	await get_tree().process_frame
	if _wheel_pinned:
		_close_wheel()

## Closes a pinned wheel, picking whatever it points at
func _close_wheel():
	_wheel_pinned = false
	_send_action("upgrade", false)

func _on_wheel_closed():
	_wheel_open = false
	_wheel_pinned = false
	_wheel_finger = -1
	# Back to what the left stick says
	move_stick.apply()

## Goes through the whole input pipeline, so that _input and _unhandled_input see it
func _send_action(action: String, pressed: bool):
	var event = InputEventAction.new()
	event.action = action
	event.pressed = pressed
	event.strength = 1.0 if pressed else 0.0
	Input.parse_input_event(event)

func _release_everything():
	move_stick.release()
	aim_stick.release()
	_wheel_finger = -1
	if button.is_held() or _wheel_pinned:
		button.finger = -1
		_wheel_pinned = false
		if _layout == Layout.GAME:
			_send_action("upgrade", false)
		elif _layout == Layout.END:
			_send_action("restart", false)
