extends RigidBody2D

@export var has_resources = true
@export_range(1, 100, 1) var kill_bonus = 6

@export_group("Drift")
## Damage dealt to a ship of the fleet (or the pilot) it crashes into, when drifting
@export_range(0, 100, 1) var impact_damage = 15
## Once it drifted that far without being mined, it is gone
@export var drift_range = 3500.0

## Layer of the fleet and the pilot, that a drifting asteroid crashes into
const IMPACT_MASK = 8
## Drifting asteroids that still threaten the fleet
const DRIFTING_GROUP = "drifting-asteroids"

const METEOR_EFFECT_SCRIPT = preload("res://asteroids/MeteorEffect.gd")
const BURST_SCRIPT = preload("res://fx/explosion/ExplosionBurst.gd")

## Each hit shakes the rock a little
const HIT_SHAKE = 6.0
const HIT_SHAKE_DURATION = 0.15
## Once mined, rock chunks fly off, the ore bursts out in a bluish flash
const CHUNK_COUNT = 6
const CHUNK_SIZE_MIN = 10
const CHUNK_SIZE_MAX = 20
const CHUNK_SPEED_MIN = 90.0
const CHUNK_SPEED_MAX = 220.0
const CHUNK_LIFETIME = 0.9
const MINED_FLASH_COLOR = Color(0.6, 0.8, 1.0)
const MINED_RING_COLOR = Color(0.45, 0.6, 1.0)
const MINED_BURST_SIZE = 1.3
const MINED_PUNCH_SCALE = 1.15
## Screen shake when mined, in screen pixels
const MINED_SHAKE = 3.0
## A drifting asteroid crashing into a ship bursts in fire
const IMPACT_FLASH_COLOR = Color(1.0, 0.75, 0.45)
const IMPACT_RING_COLOR = Color(1.0, 0.45, 0.2)
## Drifting asteroids are tinted, so that they stand out from the harmless ones
const DRIFTING_TINT = Color(1.0, 0.78, 0.72)

var _drifting = false
var _size_scale = 1.0
var _drift_origin = Vector2.ZERO
var _meteor_effect: Node2D

var sprites = [
	{
		"base": preload("res://asteroids/asteroide1.png"),
		"minerals": preload("res://asteroids/asteroide_minerais1.png")
	},
	{
		"base": preload("res://asteroids/asteroide2.png"),
		"minerals": preload("res://asteroids/asteroide_minerais2.png")
	},
	{
		"base": preload("res://asteroids/asteroide3.png"),
		"minerals": preload("res://asteroids/asteroide_minerais3.png")
	},
]

@onready var sprite = $SpriteContainer/Sprite
@onready var sprite_container = $SpriteContainer
@onready var animation_player = $AnimationPlayer
@onready var hurt_animation = $HurtAnimation
@onready var minerals = $SpriteContainer/Minerals
@onready var mineral_particles = $MineralParticles

var bonus_resources_scene = preload("res://fx/popups/BonusResources.tscn")

func _ready():
	var random_asteroid_sprite = sprites.pick_random()
	sprite.texture = random_asteroid_sprite.base
	minerals.texture = random_asteroid_sprite.minerals
	
	sprite_container.rotation = randf_range(0, 2*PI)
	animation_player.speed_scale = randf_range(0.2, 2)
	
	if not has_resources:
		_remove_resources()
	if _size_scale != 1.0:
		_apply_size()

func _apply_size():
	sprite_container.scale = Vector2.ONE * _size_scale
	var shape: CircleShape2D = $CollisionShape2D.shape.duplicate()
	shape.radius *= _size_scale
	$CollisionShape2D.shape = shape
	var health_system = $HealthSystem
	health_system.max_health = maxi(1, roundi(health_system.max_health * _size_scale * _size_scale))
	health_system.health = health_system.max_health
	kill_bonus = maxi(1, roundi(kill_bonus * _size_scale))
	impact_damage = maxi(1, roundi(impact_damage * _size_scale))
	mineral_particles.amount = maxi(4, roundi(mineral_particles.amount * _size_scale))

## Makes a smaller (or bigger) rock: its look, its hitbox, its health, its ore and its impact.
## Call it before adding it to the tree.
func resize(size_scale: float):
	_size_scale = size_scale

## Sends the asteroid across space: it crashes into the first ship of the fleet
## it meets, unless it is mined before
func drift(velocity: Vector2):
	_drifting = true
	_drift_origin = global_position
	add_to_group(DRIFTING_GROUP)
	_meteor_effect = Node2D.new()
	_meteor_effect.set_script(METEOR_EFFECT_SCRIPT)
	add_child(_meteor_effect)
	sprite.modulate = DRIFTING_TINT
	linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	linear_velocity = velocity
	angular_velocity = randf_range(-1.0, 1.0)

	var impact_area = Area2D.new()
	impact_area.collision_layer = 0
	impact_area.collision_mask = IMPACT_MASK
	impact_area.add_child($CollisionShape2D.duplicate())
	impact_area.body_entered.connect(_on_impact)
	add_child(impact_area)

func _physics_process(_delta):
	if _drifting and global_position.distance_to(_drift_origin) > drift_range:
		queue_free()

func _on_impact(body: Node2D):
	if not has_resources:
		return
	HealthSystem.hit_health_system(body, impact_damage)
	# Shattered on the hull: the ore is lost
	_remove_resources()
	_burst(IMPACT_FLASH_COLOR, IMPACT_RING_COLOR)
	_throw_chunks()
	_throw_chunks()
	_shake_camera(MINED_SHAKE * 2.0 * _size_scale)
	sprite_container.visible = false
	mineral_particles.emitting = true
	get_tree().create_timer(2.0, false).timeout.connect(queue_free)


func _on_health_system_hp_changed(_health, _max_health, difference):
	hurt_animation.animate_hurt(sprite_container)
	if difference < 0:
		_shake_rock()

## Jolts the rock around its spot, a little less each time
func _shake_rock():
	var tween = create_tween()
	var steps = 4
	for i in steps:
		var strength = HIT_SHAKE * (1.0 - float(i) / steps)
		tween.tween_property(sprite_container, "position", Vector2.from_angle(randf() * TAU) * strength, HIT_SHAKE_DURATION / (steps + 1))
	tween.tween_property(sprite_container, "position", Vector2.ZERO, HIT_SHAKE_DURATION / (steps + 1))


func _on_health_system_dead():
	_remove_resources()
	FlockResources.earn_resources(kill_bonus)
	Events.asteroid_mined.emit()

	var bonus_resources = bonus_resources_scene.instantiate()
	bonus_resources.init(kill_bonus)
	bonus_resources.global_position = self.global_position
	WorldReference.current_world.add_child(bonus_resources)
	mineral_particles.emitting = true
	_burst(MINED_FLASH_COLOR, MINED_RING_COLOR)
	_throw_chunks()
	_shake_camera(MINED_SHAKE * _size_scale)

	# A drifting rock breaks apart for good
	if _drifting:
		_throw_chunks()
		sprite_container.visible = false
		get_tree().create_timer(2.0, false).timeout.connect(queue_free)
		return

	# What is left of the rock takes the blow
	sprite_container.scale = Vector2.ONE * MINED_PUNCH_SCALE
	create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT) \
		.tween_property(sprite_container, "scale", Vector2.ONE, 0.3)

func _burst(flash_color: Color, ring_color: Color):
	var burst = Node2D.new()
	burst.set_script(BURST_SCRIPT)
	burst.flash_color = flash_color
	burst.ring_color = ring_color
	burst.size = MINED_BURST_SIZE * _size_scale
	get_parent().add_child(burst)
	burst.global_position = global_position

## Bits of the rock fly off, spinning, and fade out: irregular shards cut out of its own texture
func _throw_chunks():
	var texture: Texture2D = sprite.texture
	var texture_size = texture.get_size()
	for i in CHUNK_COUNT:
		var radius = randf_range(CHUNK_SIZE_MIN, CHUNK_SIZE_MAX) / 2.0 * sqrt(_size_scale)
		# Taken around the middle of the texture, where the rock is
		var uv_center = Vector2(randf_range(0.3, 0.7), randf_range(0.3, 0.7)) * texture_size
		var points = PackedVector2Array()
		var uvs = PackedVector2Array()
		var corners = randi_range(4, 6)
		for corner in corners:
			var point = Vector2.from_angle((corner + randf_range(-0.3, 0.3)) * TAU / corners) * radius * randf_range(0.6, 1.0)
			points.append(point)
			uvs.append(uv_center + point)
		var chunk = Polygon2D.new()
		chunk.texture = texture
		chunk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		chunk.polygon = points
		chunk.uv = uvs
		chunk.scale = sprite.scale * _size_scale
		chunk.rotation = randf() * TAU
		get_parent().add_child(chunk)
		var direction = Vector2.from_angle((i + randf_range(-0.3, 0.3)) * TAU / CHUNK_COUNT)
		chunk.global_position = global_position + direction * 20.0 * _size_scale
		var travel = direction * randf_range(CHUNK_SPEED_MIN, CHUNK_SPEED_MAX) * CHUNK_LIFETIME
		var tween = chunk.create_tween().set_parallel()
		tween.tween_property(chunk, "global_position", chunk.global_position + travel, CHUNK_LIFETIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(chunk, "rotation", chunk.rotation + randf_range(-6.0, 6.0), CHUNK_LIFETIME)
		tween.tween_property(chunk, "scale", chunk.scale * 0.4, CHUNK_LIFETIME).set_ease(Tween.EASE_IN)
		tween.tween_property(chunk, "modulate:a", 0.0, CHUNK_LIFETIME * 0.5).set_delay(CHUNK_LIFETIME * 0.5)
		tween.chain().tween_callback(chunk.queue_free)

func _shake_camera(screen_pixels: float):
	var camera = get_viewport().get_camera_2d()
	if camera != null and camera.has_method("add_shake"):
		var distance = camera.get_screen_center_position().distance_to(global_position)
		camera.add_shake(screen_pixels * clampf(1.0 - distance / 2500.0, 0.0, 1.0))

func _remove_resources():
	minerals.texture = null
	collision_layer = 0
	collision_mask = 0
	has_resources = false
	self.remove_from_group("resources-deposit")
	remove_from_group(DRIFTING_GROUP)
	if is_instance_valid(_meteor_effect):
		_meteor_effect.extinguish()
		_meteor_effect = null
		create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.4)
