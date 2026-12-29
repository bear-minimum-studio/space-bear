@tool
extends AbstractTurret

## Shoots a laser, which hurts what it hits or heals it, depending on its scene

@export var laser_scene: PackedScene = preload("res://weapons/projectiles/laser/Laser.tscn")
@export var laser_range = 300.0
@export_range(1, 30) var damage_or_heal = 1
## Its laser_scene heals what it hits
@export var heals = false

func shot_power() -> int:
	return damage_or_heal

func is_healing() -> bool:
	return heals

func _on_shoot():
	var new_laser: Node2D = laser_scene.instantiate()
	new_laser.ready.connect(_init_laser.bind(new_laser))
	WorldReference.current_world.add_child(new_laser)

func _init_laser(laser: Node2D):
	laser.init(laser_range, shooter, damage_or_heal)
	laser.global_rotation = self.global_rotation
	laser.global_position = nozzle.global_position
	laser.shoot()
