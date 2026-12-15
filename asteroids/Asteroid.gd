extends RigidBody2D

@export var has_resources = true
@export_range(1, 100, 1) var kill_bonus = 10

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
## Drifting asteroids are tinted, so that they stand out from the harmless ones
const DRIFTING_TINT = Color(1.0, 0.78, 0.72)

var _drifting = false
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

var bonus_resources_scene = preload("res://hud/BonusResources.tscn")

func _ready():
	var random_asteroid_sprite = sprites.pick_random()
	sprite.texture = random_asteroid_sprite.base
	minerals.texture = random_asteroid_sprite.minerals
	
	sprite_container.rotation = randf_range(0, 2*PI)
	animation_player.speed_scale = randf_range(0.2, 2)
	
	if not has_resources:
		_remove_resources()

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
	hurt_animation.animate_hurt(sprite_container)
	mineral_particles.emitting = true
	var tween = create_tween()
	tween.tween_property(sprite_container, "modulate:a", 0.0, 0.4)
	tween.tween_callback(queue_free)


func _on_health_system_hp_changed(_health, _max_health, _difference):
	hurt_animation.animate_hurt(sprite_container)


func _on_health_system_dead():
	_remove_resources()
	FlockResources.earn_resources(kill_bonus)
	Events.asteroid_mined.emit()

	var bonus_resources = bonus_resources_scene.instantiate()
	bonus_resources.init(kill_bonus)
	bonus_resources.global_position = self.global_position
	WorldReference.current_world.add_child(bonus_resources)
	mineral_particles.emitting = true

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
