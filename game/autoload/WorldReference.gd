extends Node

var current_world: AbstractWorld = null

## The current sector if it is on screen, null between two sectors
func world_in_play() -> AbstractWorld:
	if is_instance_valid(current_world) and current_world.is_inside_tree():
		return current_world
	return null
