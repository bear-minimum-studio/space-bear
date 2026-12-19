extends Node2D

## The heavier blow of a hit on a ship that matters: a dull thud and a short screen shake.
## Bullets come in bursts, so after one, the next hits stay quiet until Cooldown runs out.

@export var health_system: HealthSystem
## Screen shake in screen pixels, when the ship is at the center of the screen.
## It fades out with the ship's distance from it.
@export_range(0.0, 20.0, 0.5) var shake = 5.0
## Past that distance from the center of the screen, in world units, no shake
@export var shake_distance = 2500.0

@onready var cooldown: Timer = $Cooldown
@onready var sound: AudioStreamPlayer2D = $Sound

func _ready():
	if health_system != null:
		health_system.hp_changed.connect(_on_hp_changed)

func _on_hp_changed(_health, _max_health, difference):
	if difference < 0:
		play()

func play():
	if not cooldown.is_stopped():
		return
	cooldown.start()
	sound.play()
	_shake_camera()

func _shake_camera():
	var camera = get_viewport().get_camera_2d()
	if camera == null or not camera.has_method("add_shake"):
		return
	var distance = camera.get_screen_center_position().distance_to(global_position)
	var strength = shake * clampf(1.0 - distance / shake_distance, 0.0, 1.0)
	if strength > 0.0:
		camera.add_shake(strength)
