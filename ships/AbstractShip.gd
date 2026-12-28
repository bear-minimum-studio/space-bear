extends CharacterBody2D

class_name AbstractShip

@export_category("Ship properties")
@export_range(0,300,5,"or_greater") var speed : float = 50
@export_range(0.0,50.0,0.1,"or_greater") var rotation_speed : float = 10.0
@export_range(0.0,50.0,0.1,"or_greater") var acceleration : float = 10.0
@export_range(0.0,50.0,0.1,"or_greater") var brake : float = 10.0
@export_range(1.0, 5.0, 0.5) var explosion_scale = 1.0
@export_range(0.0,200.0,1.0,"or_greater") var position_tolerance: float = 5.0
@export var default_behavior_scene: PackedScene
@export var debug_enabled : bool = false

## The nodes every ship has, from AbstractShip.tscn: its hull, its flames, its weapons,
## its health, and what is written around it, which never turns with it
@onready var ship: Sprite2D = $Ship
@onready var flammes: Sprite2D = $Flammes
@onready var turrets: Turrets = $Turrets
@onready var health_system: HealthSystem = $HealthSystem
@onready var ui: Node2D = $UI
@onready var health_bar = $UI/HealthBar
@onready var rotation_target: float = rotation

var movement_target: Vector2
var behavior : AbstractShipBehavior

func _ready():
	if default_behavior_scene != null and behavior == null:
		set_behavior(default_behavior_scene.instantiate())
	turrets.init(self)

func _process(_delta):
	if debug_enabled:
		queue_redraw()

func _physics_process(delta):
	if Engine.is_editor_hint():
		return
	_set_rotation_target()
	rotation = lerp_angle(rotation, rotation_target, rotation_speed * delta)
	_set_velocity(delta)
	move_and_slide()

## Coming out of a wormhole or going into one: moved by something else, no damage, no health bar.
## Also works before the ship enters the tree.
func take_out_of_play():
	_set_in_play(false)

func put_in_play():
	_set_in_play(true)

func is_in_play() -> bool:
	return process_mode != Node.PROCESS_MODE_DISABLED

func _set_in_play(in_play: bool):
	process_mode = Node.PROCESS_MODE_INHERIT if in_play else Node.PROCESS_MODE_DISABLED
	$HealthSystem.invulnerable = not in_play
	$UI.visible = in_play

func remove_behavior():
	if behavior != null:
		behavior.free()

func set_behavior(new_behavior: AbstractShipBehavior):
	remove_behavior()
	add_child(new_behavior)
	behavior = new_behavior

func _distance_to_target():
	return (global_position - movement_target).length()

func _movement_target_reached():
	return _distance_to_target() < position_tolerance

func _set_rotation_target():
	if _movement_target_reached():
		return
	
	var direction = (movement_target - global_position).normalized()
	rotation_target = direction.angle()

func _set_velocity(delta):
	var curr_speed: float
	if _movement_target_reached():
		curr_speed = lerp(velocity.length(), 0.0, brake * delta)
		flammes.visible = false
	else:
		curr_speed = lerp(velocity.length(), _wanted_speed(), acceleration * delta)
		flammes.visible = true
	velocity = curr_speed * Vector2.from_angle(rotation)

## How fast it flies to its target
func _wanted_speed() -> float:
	return speed

func _on_health_system_dead():
	Events.dead_ship.emit(self)
	_on_dead()

func _on_health_system_hp_changed(_health, _max_health, difference):
	if difference < 0:
		Events.ship_hurt.emit(self)

func _draw():
	if debug_enabled:
		# Target speed
		draw_line(Vector2.ZERO, speed * Vector2.RIGHT, Color.DARK_GOLDENROD, 2.0)
		# Target
		draw_line(Vector2.ZERO, (movement_target - global_position).rotated(-global_rotation), Color.CYAN, 2.0)

func _on_dead():
	Effects.explode(global_position, explosion_scale)
