extends PanelContainer
class_name Dialogue

## The characters talk: the game stops, the camera rushes to the one who speaks, and the player reads
## at their own pace. Fire or the action button completes the line, then goes to the next one; pause skips everything.
## Shown through Events.dialogue. Only for the quiet moments, as the start of a sector:
## what is said in the middle of the action goes in a short bubble (see AbstractWorld.bark).
## A dialogue can hold several lines, separated by an empty line.
## A line starting with a name in brackets is said by someone else than the commander (see AbstractWorld.speaker):
##   [Civilian] We're all going to die!

## Off, nobody says anything and the game never stops: for the tests and the balance runs, where nobody reads
static var enabled = true

## Out of the way during a dialogue
@export var hidden_ui: Array[CanvasItem] = []

## Seconds per character for the typewriter
const TYPE_SPEED = 0.02
## The player may be shooting when the dialogue opens: the first line can't be skipped that soon
const OPENING_GUARD = 0.4
const UI_FADE_DURATION = 0.15
const DEFAULT_SPEAKER = "Commander"

@onready var line_label: Label = %Line
@onready var speaker_label: Label = %Speaker
## What to press, once the line is complete
@onready var next_prompt: Control = %NextPrompt
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _queue: Array[String] = []
var _typing: Tween
## On screen: the player can go on
var _is_shown = false
var _shown_for = 0.0
var _ui_opacity: Dictionary[CanvasItem, float] = {}

func _ready():
	Events.dialogue.connect(_on_dialogue)

func _exit_tree():
	Events.dialogue_open = false

## The speaker and the text of a line: "[Name] text" is said by Name, anything else by the commander
static func parse_line(line: String) -> Array[String]:
	if line.begins_with("["):
		var end = line.find("]")
		if end > 1:
			return [line.substr(1, end - 1).strip_edges(), line.substr(end + 1).strip_edges()]
	return [DEFAULT_SPEAKER, line]

func _on_dialogue(text: String):
	if not enabled:
		return
	for line in text.split("\n\n", false):
		if line.strip_edges() != "":
			_queue.append(line.strip_edges())
	if not _queue.is_empty() and not Events.dialogue_open:
		Events.dialogue_open = true
		_open()

func _open():
	# Paused by something else, as the warp screen: that one goes first
	while get_tree().paused:
		await get_tree().process_frame
	get_tree().paused = true
	for ui in hidden_ui:
		_ui_opacity[ui] = ui.modulate.a
		create_tween().tween_property(ui, "modulate:a", 0.0, UI_FADE_DURATION)
	# Frozen in the middle of a sentence
	get_tree().call_group(SpeechBubble.GROUP, "hide")
	_say(_queue.pop_front())
	animation_player.play(&"open")
	_shown_for = 0.0
	_is_shown = true

func _say(line: String):
	var parsed = parse_line(line)
	speaker_label.text = parsed[0]
	line_label.text = parsed[1]
	line_label.visible_ratio = 0.0
	next_prompt.modulate.a = 0.0
	_typing = create_tween()
	_typing.tween_property(line_label, "visible_ratio", 1.0, parsed[1].length() * TYPE_SPEED)
	_typing.tween_property(next_prompt, "modulate:a", 1.0, 0.1)
	var world = WorldReference.current_world
	var speaker = world.speaker(parsed[0])
	if speaker != null:
		world.camera.focus_on_speaker(speaker)

func _process(delta):
	if not _is_shown:
		return
	_shown_for += delta
	if Input.is_action_just_pressed("pause"):
		_queue.clear()
		_close()
	elif _shown_for > OPENING_GUARD and (Input.is_action_just_pressed("fire")
			or Input.is_action_just_pressed("upgrade") or Input.is_action_just_pressed("ui_accept")):
		advance()

## Completes the line, or goes to the next one
func advance():
	if line_label.visible_ratio < 1.0:
		_typing.kill()
		line_label.visible_ratio = 1.0
		next_prompt.modulate.a = 1.0
	elif not _queue.is_empty():
		_say(_queue.pop_front())
	else:
		_close()

## The game goes on once the camera is back on the pilot
func _close():
	_is_shown = false
	_typing.kill()
	animation_player.play(&"close")
	for ui in _ui_opacity:
		create_tween().tween_property(ui, "modulate:a", _ui_opacity[ui], UI_FADE_DURATION)
	_ui_opacity.clear()
	await WorldReference.current_world.camera.release_focus()
	get_tree().paused = false
	get_tree().call_group(SpeechBubble.GROUP, "show")
	Events.dialogue_open = false
	Events.dialogue_done.emit()
	# Asked for while this one was closing
	if not _queue.is_empty() and not Events.dialogue_open:
		Events.dialogue_open = true
		_open()
