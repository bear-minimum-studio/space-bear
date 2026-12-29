@tool
extends AbstractTurret

## Launches homing missiles at what it aims at (see Missile): slow to reload, but they follow their target

@export var missile_scene: PackedScene = preload("res://weapons/projectiles/missile/PlayerMissile.tscn")
## Its top speed: it leaves slower
@export_range(50.0, 1000.0, 10.0, "or_greater") var missile_speed = 420.0
@export_range(1, 200) var missile_damage = 50
@export_range(0.1, 4.0, 0.1) var missile_size = 1.0

func shot_power() -> int:
	return missile_damage

func shot_power_on_shields() -> int:
	var missile: Missile = missile_scene.instantiate()
	var factor = missile.shield_damage_factor
	missile.free()
	return roundi(missile_damage * factor)

func _on_shoot():
	var missile: Missile = missile_scene.instantiate()
	missile.launch(nozzle.global_position, global_rotation, missile_speed, missile_damage, missile_size, target)
