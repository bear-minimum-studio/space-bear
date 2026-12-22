extends Node2D
class_name SpeechBubble

## A short line said by a ship, written right above it rather than on the radio.
## It pops up, stays long enough to be read, then fades out.
## Its look and its pop and fade animations live in the scene: here, only the text,
## the size of the panel around it and how long it stays.

const GROUP = "speech-bubbles"
const SCENE_PATH = "res://ships/SpeechBubble.tscn"

## The tail points at the ship, this far under the panel
const TAIL_HEIGHT = 12.0
const HOLD_DURATION = 1.8
## Extra reading time per character
const HOLD_PER_CHARACTER = 0.04

var text = ""

@onready var panel: PanelContainer = $Panel
@onready var label: Label = $Panel/Label
@onready var hold_timer: Timer = $HoldTimer
@onready var animation_player: AnimationPlayer = $AnimationPlayer

## The ship says the line. A line it was still saying goes away.
static func say(ship: Node2D, line: String) -> SpeechBubble:
	# The ship's UI never turns with it: the bubble stays upright
	var holder: Node = ship.get_node_or_null("UI")
	if holder == null:
		holder = ship
	var previous = holder.get_node_or_null("SpeechBubble")
	if previous != null:
		previous.free()
	# Loaded here: the scene's own script cannot preload it
	var bubble: SpeechBubble = load(SCENE_PATH).instantiate()
	bubble.text = line
	holder.add_child(bubble)
	return bubble

func _ready():
	label.text = text
	panel.size = panel.get_combined_minimum_size()
	# Its tail points at the ship, right under the bubble
	panel.position = Vector2(-panel.size.x / 2.0, -TAIL_HEIGHT - panel.size.y + 2.0)
	hold_timer.wait_time = HOLD_DURATION + HOLD_PER_CHARACTER * text.length()

func _on_animation_finished(animation: StringName):
	if animation == &"pop":
		hold_timer.start()
