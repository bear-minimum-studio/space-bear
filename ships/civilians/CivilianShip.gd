extends "res://ships/civilians/AbstractCivilianShip.gd"

## The looks of a plain civilian ship, one is picked at random. Each one has its flames, at the same index.
@export var ship_textures: Array[Texture2D] = []
@export var flame_textures: Array[Texture2D] = []

func _ready():
	super._ready()
	var look = randi() % ship_textures.size()
	ship.texture = ship_textures[look]
	flammes.texture = flame_textures[look]
