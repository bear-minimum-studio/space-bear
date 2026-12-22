extends PanelContainer

## Messages from the fleet's commander during a sector, one after the other.
## Shown through Events.radio_message, they never pause the game.
## A message can hold several lines, separated by an empty line: they are shown one after the other.
## A line starting with a name in brackets is said by someone else than the commander:
##   [Civilian] We're all going to die!

const FADE_DURATION = 0.25
## Seconds per character for the typewriter
const TYPE_SPEED = 0.03
const HOLD_DURATION = 1.8
## Extra reading time per character
const HOLD_PER_CHARACTER = 0.03

const DEFAULT_SPEAKER = "Commander"

@onready var line_label: Label = %Line
@onready var speaker_label: Label = $HBox/Text/Speaker

var _queue: Array[String] = []
var _playing = false

func _ready():
	modulate.a = 0.0
	visible = false
	Events.radio_message.connect(_on_radio_message)

func _on_radio_message(text: String):
	for line in text.split("\n\n", false):
		if line.strip_edges() != "":
			_queue.append(line.strip_edges())
	if not _playing:
		_play_queue()

func _play_queue():
	_playing = true
	Events.radio_playing = true
	while not _queue.is_empty():
		await _show(_queue.pop_front())
	_playing = false
	Events.radio_playing = false
	Events.radio_messages_done.emit()

func _exit_tree():
	Events.radio_playing = false

## The speaker and the text of a line: "[Name] text" is said by Name, anything else by the commander
static func parse_line(line: String) -> Array[String]:
	if line.begins_with("["):
		var end = line.find("]")
		if end > 1:
			return [line.substr(1, end - 1).strip_edges(), line.substr(end + 1).strip_edges()]
	return [DEFAULT_SPEAKER, line]

func _show(line: String):
	var parsed = parse_line(line)
	speaker_label.text = parsed[0]
	var text = parsed[1]
	line_label.text = text
	line_label.visible_ratio = 0.0
	visible = true

	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 1.0, FADE_DURATION)
	tween.tween_property(line_label, "visible_ratio", 1.0, text.length() * TYPE_SPEED)
	tween.tween_interval(HOLD_DURATION + text.length() * HOLD_PER_CHARACTER)
	tween.tween_property(self, "modulate:a", 0.0, FADE_DURATION)
	await tween.finished
	visible = false
