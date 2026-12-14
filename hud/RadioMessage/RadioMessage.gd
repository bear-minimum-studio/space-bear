extends PanelContainer

## Messages from the fleet's commander during a sector, one after the other.
## Shown through Events.radio_message, they never pause the game.

const FADE_DURATION = 0.25
## Seconds per character for the typewriter
const TYPE_SPEED = 0.03
const HOLD_DURATION = 2.5
## Extra reading time per character
const HOLD_PER_CHARACTER = 0.03

@onready var line_label: Label = %Line

var _queue: Array[String] = []
var _playing = false

func _ready():
	modulate.a = 0.0
	visible = false
	Events.radio_message.connect(_on_radio_message)

func _on_radio_message(text: String):
	_queue.append(text)
	if not _playing:
		_play_queue()

func _play_queue():
	_playing = true
	while not _queue.is_empty():
		await _show(_queue.pop_front())
	_playing = false
	Events.radio_messages_done.emit()

func _show(text: String):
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
