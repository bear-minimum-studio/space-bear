extends Node

## Test scene for the between-sectors warp screen.
## Plays on start. Keys: 1 = civilians lost, 2 = no loss, 3 = civilians rescued, 4 = both, Space/Enter = replay last.

const BACKGROUND_DRIFT_SPEED = Vector2(-40.0, -10.0)

const SCENARIOS = {
	KEY_1: {"cleared_sector": 1, "civilians_left": 41, "lost": 5, "rescued": 0},
	KEY_2: {"cleared_sector": 2, "civilians_left": 41, "lost": 0, "rescued": 0},
	KEY_3: {"cleared_sector": 3, "civilians_left": 46, "lost": 0, "rescued": 26},
	KEY_4: {"cleared_sector": 1, "civilians_left": 44, "lost": 2, "rescued": 26},
}

@onready var background: ParallaxBackground = $ParallaxBackground
@onready var level_change = $CanvasLayer/LevelChange

var _scenario = SCENARIOS[KEY_1]
var _playing = false

func _ready():
	_play()

func _process(delta):
	background.scroll_offset += BACKGROUND_DRIFT_SPEED * delta

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and SCENARIOS.has(event.keycode):
		_scenario = SCENARIOS[event.keycode]
		_play()
	elif event.is_action_pressed("ui_accept"):
		_play()

func _play():
	if _playing:
		return
	_playing = true
	await level_change.cover(_scenario.cleared_sector, _scenario.civilians_left, _scenario.lost, _scenario.rescued)
	# In the game, the worlds are swapped here, while the screen is covered
	await level_change.reveal()
	_playing = false
