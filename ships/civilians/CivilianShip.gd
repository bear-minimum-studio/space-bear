extends AbstractCivilianShip

## The looks of a plain civilian ship, with their flames. One is picked at random.
@export var looks: Array[LayeredLook] = []

func _ready():
	super._ready()
	var look: LayeredLook = looks.pick_random()
	ship.texture = look.texture
	flammes.texture = look.overlay
