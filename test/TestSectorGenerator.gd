extends Node

## Test scene for the sector generator: plays generated sectors in the real game, with the fleet of the sector 4 preset.
## Keys: 1 to 5 = kind of sector (in the order of GeneratedWorld.recipes), N = another one of the same kind,
## R = the same one again, + and - = difficulty.
## To see a given sector: godot --path . res://test/TestSectorGenerator.tscn -- recipe=2 difficulty=3 seed=42

const GAME_SCENE = preload("res://test/sectors/Sector4.tscn")
const MAX_DIFFICULTY = 10

@onready var info: Label = $CanvasLayer/Info

var game: Node2D
var _recipes: Array[SectorRecipe] = []
var _recipe = 1
var _difficulty = 3
var _seed = 1

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	var world = load("res://world/generator/GeneratedWorld.tscn").instantiate()
	_recipes = world.recipes
	world.free()
	_seed = randi_range(1, 9999)
	for arg in OS.get_cmdline_user_args():
		var parts = arg.split("=")
		match parts[0]:
			"recipe": _recipe = clampi(int(parts[1]), 1, _recipes.size())
			"difficulty": _difficulty = clampi(int(parts[1]), 1, MAX_DIFFICULTY)
			"seed": _seed = int(parts[1])
	_play()

func _unhandled_key_input(event):
	if not event.pressed or event.echo:
		return
	if event.keycode > KEY_0 and event.keycode <= KEY_0 + _recipes.size():
		_recipe = event.keycode - KEY_0
	elif event.keycode == KEY_N:
		_seed = randi_range(1, 9999)
	elif event.keycode in [KEY_PLUS, KEY_KP_ADD, KEY_EQUAL]:
		_difficulty = mini(_difficulty + 1, MAX_DIFFICULTY)
	elif event.keycode in [KEY_MINUS, KEY_KP_SUBTRACT]:
		_difficulty = maxi(_difficulty - 1, 1)
	elif event.keycode != KEY_R:
		return
	_play()

func _play():
	if game != null:
		game.free()
	WorldReference.current_world = null
	get_tree().paused = false
	Engine.time_scale = 1.0
	FlockResources.reset()
	game = GAME_SCENE.instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	# Only this sector: the end screen comes right after it
	game.worlds.resize(game.first_world + 1)
	game.planned_sectors[game.first_world] = SectorGenerator.plan(_recipes[_recipe - 1], _difficulty, _seed)
	add_child(game)
	# On two lines: the progress of the fleet is on the right
	info.text = str(game.world.plan).replace(": ", "\n")
