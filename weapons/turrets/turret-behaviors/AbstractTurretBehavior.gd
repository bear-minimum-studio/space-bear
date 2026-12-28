extends Node
class_name AbstractTurretBehavior

# Must be child of a turret
@onready var turret: AbstractTurret = get_parent()
