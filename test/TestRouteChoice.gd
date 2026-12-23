extends Node

## Test scene for the choice of the route, in the real game: it starts at the end of sector 3.
## Keys: 0 to 9 = start over with that much fuel. Then pick a route and play on: Sector 4 to the end.

const GAME_SCENE = preload("res://test/sectors/Sector3.tscn")

var game: Node2D

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	_play(FlockResources.initial_fuel)

func _unhandled_key_input(event):
	if event.pressed and not event.echo and event.keycode >= KEY_0 and event.keycode <= KEY_9:
		_play(event.keycode - KEY_0)

func _play(fuel: int):
	if game != null:
		# Still arriving: its sector must be there before it is thrown away
		if game.route_choice.visible or not get_tree().paused:
			game.free()
		else:
			return
	get_tree().paused = false
	FlockResources.reset()
	game = GAME_SCENE.instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	game.starting_fuel = fuel
	add_child(game)
	await Events.game_ready
	game._level_change()
