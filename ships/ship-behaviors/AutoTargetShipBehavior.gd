extends "res://ships/ship-behaviors/TargetShipBehavior.gd"

class_name AutoTargetShipBehavior

func _process(_delta):
	_update_target()
	super._process(_delta)

func _update_target():
	# Ships that jumped through the wormhole are no longer allies to chase
	if target == null or not target.is_in_group(Groups.ALLY):
		var potential_targets = get_parent().get_tree().get_nodes_in_group(Groups.ALLY)
		target = Helpers.find_nearest_node(get_parent(), potential_targets)
	_update_target_position_offset()
