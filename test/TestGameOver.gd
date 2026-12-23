extends Node

## Test scene for the game over, in the real game. Keys: 1 = the pilot dies, 2 = the mothership dies, 3 = start over.
## With "-- pilot" or "-- mothership" on the command line, it happens on its own.

@onready var game = $Game

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	await Events.game_ready
	var args = OS.get_cmdline_user_args()
	if "pilot" in args:
		_kill(game.world.player)
	elif "mothership" in args:
		_kill(game.world.mother_ship)

func _unhandled_input(event):
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1: _kill(game.world.player)
		KEY_2: _kill(game.world.mother_ship)
		KEY_3: Events.restart.emit()

func _kill(ship: Node2D):
	if not game.game_over.visible:
		ship.get_node("HealthSystem").on_hit(100000)
