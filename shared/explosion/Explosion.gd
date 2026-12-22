extends Sprite2D

## The sprite sheet, the particles and the burst play on their own, set up in the scene.
## The explosion frees itself once its particles are done.

## Big ships blow up in a few smaller explosions around the main one, one after the other
const CHAIN_MIN_SCALE = 2.0
const CHAIN_COUNT = 3
const CHAIN_DELAY_MIN = 0.08
const CHAIN_DELAY_MAX = 0.4
const CHAIN_SCALE = 0.45
## How far from the main explosion, in its own (unscaled) units
const CHAIN_SPREAD = 28.0

## Set on the smaller explosions of a chain, so that they don't chain in turn
var is_chained = false

## Screen shake of an explosion of scale 1 right under the camera, in screen pixels
const SHAKE_PER_SCALE = 4.0
## How sharply the shake drops with the distance: a big explosion far away is barely felt
const SHAKE_FALLOFF = 2.0

func _ready():
	rotation = randf() * TAU
	GameCamera.shake_from(self, SHAKE_PER_SCALE * global_scale.x, SHAKE_FALLOFF)
	if not is_chained and global_scale.x >= CHAIN_MIN_SCALE:
		_chain_explosions()

func _chain_explosions():
	var parent = get_parent()
	var center = global_position
	var size = global_scale.x
	# Loaded here: the scene cannot preload itself
	var explosion_scene: PackedScene = load(scene_file_path)
	for i in CHAIN_COUNT:
		get_tree().create_timer(randf_range(CHAIN_DELAY_MIN, CHAIN_DELAY_MAX), process_mode == PROCESS_MODE_ALWAYS).timeout.connect(func():
			if not is_instance_valid(parent):
				return
			var explosion = explosion_scene.instantiate()
			explosion.is_chained = true
			explosion.process_mode = process_mode
			explosion.scale = Vector2.ONE * size * CHAIN_SCALE * randf_range(0.8, 1.2)
			parent.add_child(explosion)
			explosion.global_position = center + Vector2.from_angle(randf() * TAU) * CHAIN_SPREAD * size * randf_range(0.4, 1.0))
