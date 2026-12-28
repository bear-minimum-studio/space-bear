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

## A bubble that stays on screen keeps that far from its edges, in screen proportion: the HUD is there
const SCREEN_MARGIN = Vector2(0.18, 0.2)

var text = ""
## Stays on screen when the ship is not, on its side
var keep_on_screen = false
## Where the tail points, from the ship
var _rest_position = Vector2.ZERO

@onready var panel: PanelContainer = $Panel
@onready var tail: Node2D = $Tail
@onready var tail_border: Node2D = $TailBorder
@onready var label: Label = $Panel/Label
@onready var hold_timer: Timer = $HoldTimer
@onready var animation_player: AnimationPlayer = $AnimationPlayer

## The ship says the line. A line it was still saying goes away.
## An important line can stay on screen even if the ship is far from the pilot.
static func say(ship: Node2D, line: String, stays_on_screen := false) -> SpeechBubble:
	var holder = _holder_of(ship)
	var previous = of(ship)
	if previous != null:
		previous.free()
	# Loaded here: the scene's own script cannot preload it
	var bubble: SpeechBubble = load(SCENE_PATH).instantiate()
	bubble.text = line
	bubble.keep_on_screen = stays_on_screen
	# Big ships have a marker for it, clear of their hull
	var anchor: Node2D = holder.get_node_or_null("SpeechAnchor")
	if anchor != null:
		bubble.position = anchor.position
	holder.add_child(bubble)
	return bubble

## What the ship is saying, null if it is quiet
static func of(ship: Node2D) -> SpeechBubble:
	return _holder_of(ship).get_node_or_null("SpeechBubble")

## The ship's UI never turns with it: the bubble stays upright. The ships of the cinematics have none.
static func _holder_of(ship: Node2D) -> Node:
	return ship.get_node("UI") if ship.has_node("UI") else ship

func _ready():
	label.text = text
	panel.size = panel.get_combined_minimum_size()
	# Its tail points at the ship, right under the bubble
	panel.position = Vector2(-panel.size.x / 2.0, -TAIL_HEIGHT - panel.size.y + 2.0)
	_rest_position = position
	set_process(keep_on_screen)
	if keep_on_screen:
		_stay_on_screen()
	hold_timer.wait_time = HOLD_DURATION + HOLD_PER_CHARACTER * text.length()

func _process(_delta):
	_stay_on_screen()

func _stay_on_screen():
	var wanted: Vector2 = get_parent().to_global(_rest_position)
	var screen = get_canvas_transform().affine_inverse() * get_viewport_rect()
	screen = screen.grow_individual(-screen.size.x * SCREEN_MARGIN.x, -screen.size.y * SCREEN_MARGIN.y,
		-screen.size.x * SCREEN_MARGIN.x, -screen.size.y * SCREEN_MARGIN.y)
	# The bubble is above and around the point of its tail
	var first = screen.position + Vector2(panel.size.x / 2.0, panel.size.y + TAIL_HEIGHT)
	global_position = wanted.clamp(first, Vector2(maxf(screen.end.x - panel.size.x / 2.0, first.x), maxf(screen.end.y, first.y)))
	# Away from the ship, it has nothing to point at
	tail.visible = global_position.distance_to(wanted) < 1.0
	tail_border.visible = tail.visible

func _on_animation_finished(animation: StringName):
	if animation == &"pop":
		hold_timer.start()
