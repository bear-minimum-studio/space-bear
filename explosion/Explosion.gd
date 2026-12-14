extends Sprite2D
@onready var gpu_particles_2d = $GPUParticles2D

const BURST_SCRIPT = preload("res://explosion/ExplosionBurst.gd")

## Screen shake of an explosion of scale 1 right under the camera, in screen pixels
const SHAKE_PER_SCALE = 4.0
## Explosions further from the camera than this, in world units, don't shake the screen
const SHAKE_RANGE = 2500.0

func _ready():
	gpu_particles_2d.emitting = true
	rotation = randf() * TAU
	var burst = Node2D.new()
	burst.set_script(BURST_SCRIPT)
	add_child(burst)
	_shake_camera()
	
	# Free the explosion a few seconds after it's mounted
	# hardcoded and arbitrary value because there is no signal
	# coming from particles emitter to indicate the end
	await get_tree().create_timer(5).timeout
	self.queue_free()

## The closer and the bigger, the stronger
func _shake_camera():
	var camera = get_viewport().get_camera_2d()
	if camera == null or not camera.has_method("add_shake"):
		return
	var distance = camera.get_screen_center_position().distance_to(global_position)
	var falloff = clampf(1.0 - distance / SHAKE_RANGE, 0.0, 1.0)
	camera.add_shake(SHAKE_PER_SCALE * global_scale.x * falloff * falloff)
