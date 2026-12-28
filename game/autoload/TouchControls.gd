extends CanvasLayer

## On-screen controls for touch screens (mobile web).
## They play the part of a controller: the left stick feeds the go_* actions,
## the right stick feeds the look_* actions and fires when pushed far enough,
## and the action button sends the actions the scene listens to.
## They only show up on a phone, or once the player touches the screen (InputMode.TOUCH).
##
## The upgrade menu is made of plain buttons: these controls leave the screen while it is open.
##
## Both sticks are floating: each one appears where its finger lands,
## on its own half of the screen (see TouchStick).
## Their places, sizes and actions are set in the scene.

const PROLOGUE_SCENE = "res://cinematics/prologue/Prologue.tscn"

## END: the run is over, only the button is left, to restart
enum Layout { NONE, CINEMATIC, GAME, END }

var _layout = Layout.NONE
var _upgrade_menu_open = false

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
	Events.opening_ship_upgrades.connect(func(_ship): _upgrade_menu_open = true)
	Events.closing_ship_upgrades.connect(func(): _upgrade_menu_open = false)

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
	if _upgrade_menu_open:
		return Layout.NONE
	# Tap anywhere: next line. Button: skip.
	if Events.dialogue_open:
		return Layout.CINEMATIC
	return Layout.END if game.is_run_over else Layout.GAME

func _set_layout(layout: Layout):
	_release_everything()
	_layout = layout
	visible = layout != Layout.NONE
	# Menus are plain buttons that need touches turned into clicks.
	# In game, those clicks would fire and open the upgrade menu on their own.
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
		elif event.index == move_stick.finger:
			move_stick.release()
		elif event.index == aim_stick.finger:
			aim_stick.release()

func _on_drag(event: InputEventScreenDrag):
	var touch_position = canvas.make_input_local(event).position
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
	_send_action("upgrade", pressed)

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
	if button.is_held():
		button.finger = -1
		if _layout == Layout.GAME:
			_send_action("upgrade", false)
		elif _layout == Layout.END:
			_send_action("restart", false)
