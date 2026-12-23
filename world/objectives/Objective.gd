extends Resource
class_name Objective

enum Type {
	## Not tracked: the objective is only displayed
	NONE,
	UPGRADE_SHIPS,
	DESTROY_ENEMIES,
	MINE_ASTEROIDS,
	## Its target count is the number of stranded ships of the sector's Regroup
	RESCUE_SHIPS,
	COLLECT_FUEL,
}

@export var text = ""
@export var type: Type = Type.NONE
## How many times the action must happen to complete the objective
@export_range(1, 100) var target_count = 1

@export_group("Steps")
## Said when the objective shows up, in a sector whose objectives come one step at a time
@export_multiline var message = ""
## Shows up together with the objective before it, as part of the same step
@export var with_previous = false
