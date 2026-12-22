extends Node
class_name AbstractTurretBehavior

# Must be child of a turret
@onready var turret = get_parent()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta):
	pass
