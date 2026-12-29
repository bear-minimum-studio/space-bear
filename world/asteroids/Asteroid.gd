extends RigidBody2D

@export var has_resources = true
@export_range(1, 100, 1) var kill_bonus = 6
## The looks of a rock, with their ore. One is picked at random.
@export var looks: Array[LayeredLook] = []

@export_group("Drift")
## Damage dealt to a ship of the fleet (or the pilot) it crashes into, when drifting
@export_range(0, 100, 1) var impact_damage = 15
## A shield stops it, at a high cost: the damage of the impact is multiplied by that much
@export_range(1.0, 10.0, 0.5) var shield_damage_factor = 4.0
## Once it drifted that far without being mined, it is gone
@export var drift_range = 6000.0

@export_group("Look")
## Once mined, rock chunks fly off, the ore bursts out in a bluish flash
@export_range(0, 20) var chunk_count = 6
@export var mined_flash_color = Color(0.6, 0.8, 1.0)
@export var mined_ring_color = Color(0.45, 0.6, 1.0)
@export_range(0.1, 5.0, 0.1) var mined_burst_size = 1.3
## Screen shake when mined, in screen pixels
@export_range(0.0, 20.0, 0.5) var mined_shake = 3.0
## A drifting asteroid crashing into a ship bursts in fire
@export var impact_flash_color = Color(1.0, 0.75, 0.45)
@export var impact_ring_color = Color(1.0, 0.45, 0.2)
## Drifting asteroids are tinted, so that they stand out from the harmless ones
@export var drifting_tint = Color(1.0, 0.78, 0.72)

const BURST_SCENE = preload("res://shared/explosion/ExplosionBurst.tscn")

## Each hit shakes the rock a little
const HIT_SHAKE = 6.0
const HIT_SHAKE_DURATION = 0.15
const CHUNK_SIZE_MIN = 10
const CHUNK_SIZE_MAX = 20
const CHUNK_SPEED_MIN = 90.0
const CHUNK_SPEED_MAX = 220.0
const CHUNK_LIFETIME = 0.9
const MINED_PUNCH_SCALE = 1.15
## In seconds
const PARTICLES_DURATION = 2.0

## The rocks that stay in place stop the bullets of both sides, with or without ore: a wall to hide behind
const WALL_LAYER = 7

var _drifting = false
var _size_scale = 1.0
var _drift_origin = Vector2.ZERO

@onready var sprite = $SpriteContainer/Sprite
@onready var sprite_container = $SpriteContainer
@onready var animation_player = $AnimationPlayer
@onready var minerals = $SpriteContainer/Minerals
@onready var mineral_particles = $MineralParticles
## Crashes into the fleet and the pilot, once drifting
@onready var impact_area: Area2D = $ImpactArea
@onready var meteor_effect = $MeteorEffect

func _ready():
	var look: LayeredLook = looks.pick_random()
	sprite.texture = look.texture
	minerals.texture = look.overlay
	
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
	$ImpactArea/CollisionShape2D.shape = shape
	var health_system = $HealthSystem
	# Still full, so its health follows
	health_system.max_health = maxi(1, roundi(health_system.max_health * _size_scale * _size_scale))
	kill_bonus = maxi(1, roundi(kill_bonus * _size_scale))
	impact_damage = maxi(1, roundi(impact_damage * _size_scale))
	mineral_particles.amount = maxi(4, roundi(mineral_particles.amount * _size_scale))

## Makes a smaller (or bigger) rock: its look, its hitbox, its health, its ore and its impact.
## Call it before adding it to the tree.
func resize(size_scale: float):
	_size_scale = size_scale

func radius() -> float:
	return $CollisionShape2D.shape.radius

## Sends the asteroid across space: it crashes into the first ship of the fleet
## it meets, unless it is mined before
func drift(velocity: Vector2):
	_drifting = true
	_drift_origin = global_position
	set_collision_layer_value(WALL_LAYER, false)
	add_to_group(Groups.DRIFTING_ASTEROIDS)
	meteor_effect.ignite()
	sprite.modulate = drifting_tint
	linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	linear_velocity = velocity
	angular_velocity = randf_range(-1.0, 1.0)
	impact_area.set_deferred("monitoring", true)

func _physics_process(_delta):
	if _drifting and global_position.distance_to(_drift_origin) > drift_range:
		queue_free()

## A ship, or the shield around it, that it meets first
func _on_impact(victim: Node2D):
	if not has_resources:
		return
	HealthSystem.hit_health_system(victim, roundi(impact_damage * (shield_damage_factor if victim is Shield else 1.0)))
	# Shattered on the hull: the ore is lost
	_remove_resources()
	_burst(impact_flash_color, impact_ring_color)
	_throw_chunks()
	_throw_chunks()
	GameCamera.shake_from(self, mined_shake * 2.0 * _size_scale)
	mineral_particles.emitting = true
	_vanish()

func _on_health_system_hp_changed(_health, _max_health, difference):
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
	Effects.show_ore_gain(global_position, kill_bonus)
	mineral_particles.emitting = true
	_burst(mined_flash_color, mined_ring_color)
	_throw_chunks()
	GameCamera.shake_from(self, mined_shake * _size_scale)

	# A drifting rock breaks apart for good
	if _drifting:
		_throw_chunks()
		_vanish()
		return

	# What is left of the rock takes the blow
	sprite_container.scale = Vector2.ONE * MINED_PUNCH_SCALE
	create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT) \
		.tween_property(sprite_container, "scale", Vector2.ONE, 0.3)

## Nothing left of the rock, which is freed once its particles are gone
func _vanish():
	sprite_container.visible = false
	get_tree().create_timer(PARTICLES_DURATION, false).timeout.connect(queue_free)

func _burst(flash_color: Color, ring_color: Color):
	var burst = BURST_SCENE.instantiate()
	burst.flash_color = flash_color
	burst.ring_color = ring_color
	burst.size = mined_burst_size * _size_scale
	get_parent().add_child(burst)
	burst.global_position = global_position

## Bits of the rock fly off, spinning, and fade out: irregular shards cut out of its own texture
func _throw_chunks():
	var texture: Texture2D = sprite.texture
	var texture_size = texture.get_size()
	for i in chunk_count:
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
		var direction = Vector2.from_angle((i + randf_range(-0.3, 0.3)) * TAU / chunk_count)
		chunk.global_position = global_position + direction * 20.0 * _size_scale
		var travel = direction * randf_range(CHUNK_SPEED_MIN, CHUNK_SPEED_MAX) * CHUNK_LIFETIME
		var tween = chunk.create_tween().set_parallel()
		tween.tween_property(chunk, "global_position", chunk.global_position + travel, CHUNK_LIFETIME) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(chunk, "rotation", chunk.rotation + randf_range(-6.0, 6.0), CHUNK_LIFETIME)
		tween.tween_property(chunk, "scale", chunk.scale * 0.4, CHUNK_LIFETIME).set_ease(Tween.EASE_IN)
		tween.tween_property(chunk, "modulate:a", 0.0, CHUNK_LIFETIME * 0.5).set_delay(CHUNK_LIFETIME * 0.5)
		tween.chain().tween_callback(chunk.queue_free)

func _remove_resources():
	minerals.texture = null
	# Once empty, a rock that stays in place still stops the bullets
	if _drifting:
		collision_layer = 0
	has_resources = false
	self.remove_from_group(Groups.RESOURCES_DEPOSIT)
	remove_from_group(Groups.DRIFTING_ASTEROIDS)
	if is_instance_valid(meteor_effect) and meteor_effect.is_burning():
		meteor_effect.extinguish()
		create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.4)
