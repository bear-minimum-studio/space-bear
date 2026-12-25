extends Node

## Test scene for the end of the game: the fleet of the sector 6 preset jumps home right away.
## Key: R = again. Works on the end screen too.

const GAME_SCENE = preload("res://test/sectors/Sector6.tscn")

var game: Node2D

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	_play()

func _unhandled_key_input(event):
	if event.pressed and not event.echo and event.keycode == KEY_R:
		_play()

func _play():
	if game != null:
		game.free()
	WorldReference.current_world = null
	get_tree().paused = false
	FlockResources.reset()
	game = GAME_SCENE.instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	game.keep_record = false
	add_child(game)
	var started_game = game
	await Events.game_ready
	if game == started_game:
		game._level_change()
