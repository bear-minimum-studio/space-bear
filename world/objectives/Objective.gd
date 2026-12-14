extends Resource
class_name Objective

enum Type {
	## Not tracked: the objective is only displayed
	NONE,
	UPGRADE_SHIPS,
	DESTROY_ENEMIES,
	MINE_ASTEROIDS,
}

@export var text = ""
@export var type: Type = Type.NONE
## How many times the action must happen to complete the objective
@export_range(1, 100) var target_count = 1
