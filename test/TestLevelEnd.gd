extends Node

## Test scene for the end screen. Keys: 1 to 5 = from everyone saved to nobody, 6 = no new record,
## 7 and 8 = a lot more civilians.
## With "-- 5" on the command line, starts with that case.

const SCENARIOS = {
	KEY_1: {"saved": 46, "lost": 0, "left_behind": 0, "best": 38},
	KEY_2: {"saved": 38, "lost": 5, "left_behind": 3, "best": 30},
	KEY_3: {"saved": 24, "lost": 22, "left_behind": 0, "best": 0},
	KEY_4: {"saved": 6, "lost": 40, "left_behind": 0, "best": 0},
	KEY_5: {"saved": 0, "lost": 46, "left_behind": 0, "best": 0},
	KEY_6: {"saved": 38, "lost": 8, "left_behind": 0, "best": 41},
	KEY_7: {"saved": 96, "lost": 24, "left_behind": 0, "best": 0},
	KEY_8: {"saved": 950, "lost": 150, "left_behind": 100, "best": 0},
}

@onready var level_end: LevelEnd = $CanvasLayer/LevelEnd

func _ready():
	var args = OS.get_cmdline_user_args()
	_show(SCENARIOS[KEY_0 + int(args[0]) if args.size() > 0 else KEY_2])

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo and SCENARIOS.has(event.keycode):
		_show(SCENARIOS[event.keycode])

func _show(scenario: Dictionary):
	level_end.show_result(scenario.saved, scenario.lost, scenario.left_behind, scenario.best)
