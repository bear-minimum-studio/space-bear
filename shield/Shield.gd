@tool
extends Area2D
class_name Shield

const COLLISION_MARGIN = 10

@onready var collision_shape_2d = $CollisionShape2D
@onready var health_system = $HealthSystem
@onready var old_collision_layer = collision_layer
@export_range(1.0, 30.0) var recharge_delay_seconds = 5.0
@onready var sprite_2d = $Sprite2D

@export var max_health = 20 :
	set(new_max_health):
		max_health = new_max_health
		_initialize_max_health()

@export_color_no_alpha var shield_color: Color = Color("#0096ff") :
	set(new_color):
		shield_color = new_color
		_update_shield_color()

# if you change default shield size, please keep this value in sync 
# in _update_shield_size's "default_size" default argument value
@export var shield_size: float = 100.0 :
	set(new_shield_size):
		shield_size = new_shield_size
		_update_shield_size()


## Time for an empty shield to fill up again, once it starts recharging
const RECHARGE_DURATION = 1.5
## Once full again, a short glow and swell
const FULL_FLASH_INTENSITY = 0.6
const FULL_POP_SCALE = 1.08
## How much brighter the shield gets during a flash of full intensity
const FLASH_BRIGHTNESS = 2.5
## A broken shield bursts, then grows back when it comes back online
const BREAK_DURATION = 0.3
const BREAK_SCALE = 1.3
const REBOOT_DURATION = 0.45

signal shield_hp_changed

## Seconds left before the shield starts recharging
var _recharge_wait = 0.0
## Health recharged but not given yet, health being whole points
var _recharge_progress = 0.0
var _broken = false
var _flash_tween: Tween

func _ready():
	_update_shield_size()
	_update_shield_color()
	if Engine.is_editor_hint():
		return
	health_system.hp_changed.connect(_on_hit)
	health_system.dead.connect(_on_dead)
	_initialize_max_health()

func _update_shield_color():
	if sprite_2d != null:
		sprite_2d.material.set_shader_parameter('color', shield_color)

func _on_hit(health, max_health, difference):
	# The shield gets more see-through as it weakens, and solid again as it recharges
	var health_amount = clampf(health / float(max_health), 0.0, 1.0)
	var tween_opacity = create_tween()
	tween_opacity.tween_property(sprite_2d, "material:shader_parameter/opacity", health_amount, 0.05)

	if difference >= 0:
		return
	_recharge_wait = recharge_delay_seconds
	_recharge_progress = 0.0

	var hit_increase = 0.17
	var current_intensity = sprite_2d.material.get_shader_parameter('hit_intensity');
	_flash(min(1.0, current_intensity + hit_increase), 0.1, 0.3)

func _process(delta):
	if Engine.is_editor_hint() or _broken:
		return
	if health_system.health >= health_system.max_health:
		return
	if _recharge_wait > 0.0:
		_recharge_wait -= delta
		return

	_recharge_progress += delta * health_system.max_health / RECHARGE_DURATION
	var points = floori(_recharge_progress)
	if points > 0:
		_recharge_progress -= points
		health_system.heal(points)
		if health_system.health >= health_system.max_health:
			_on_fully_recharged()

## Glows for a moment
func _flash(intensity: float, rise: float, fall: float):
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(sprite_2d, "material:shader_parameter/hit_intensity", intensity, rise)
	_flash_tween.parallel().tween_property(sprite_2d, "modulate", Color.WHITE * (1.0 + FLASH_BRIGHTNESS * intensity), rise)
	_flash_tween.tween_property(sprite_2d, "material:shader_parameter/hit_intensity", 0.0, fall)
	_flash_tween.parallel().tween_property(sprite_2d, "modulate", Color.WHITE, fall)

func _on_fully_recharged():
	_flash(FULL_FLASH_INTENSITY, 0.08, 0.4)
	scale = Vector2.ONE * FULL_POP_SCALE
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(self, "scale", Vector2.ONE, 0.35)


# update default_size value here if you change it in @export shield_size
func _update_shield_size(default_size: float = 100.0):
	if collision_shape_2d != null:
		collision_shape_2d.shape.radius = shield_size + COLLISION_MARGIN
	if sprite_2d != null:
		var sprite_scale = shield_size / default_size
		sprite_2d.apply_scale(Vector2(sprite_scale,sprite_scale))

func _initialize_max_health():
	if health_system != null:
		health_system.max_health = max_health

## Bursts out, stays down for a while, then grows back and recharges
func _on_dead():
	_broken = true
	self.collision_layer = 0
	_flash(1.0, 0.03, BREAK_DURATION)
	var burst = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	burst.tween_property(self, "scale", Vector2.ONE * BREAK_SCALE, BREAK_DURATION)
	burst.tween_property(self, "modulate:a", 0.0, BREAK_DURATION)
	await burst.finished
	_toggle_shield(false)

	await get_tree().create_timer(recharge_delay_seconds, false).timeout
	_toggle_shield(true)
	scale = Vector2.ONE * 0.2
	modulate.a = 0.0
	var reboot = create_tween().set_parallel()
	reboot.tween_property(self, "scale", Vector2.ONE, REBOOT_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	reboot.tween_property(self, "modulate:a", 1.0, REBOOT_DURATION * 0.5)
	_flash(0.8, 0.05, REBOOT_DURATION)
	# Back online with a sliver of energy, then fills up.
	# A big hit may have taken its health below zero.
	_broken = false
	_recharge_wait = 0.0
	_recharge_progress = 0.0
	health_system.health = 0
	health_system.heal(1)

func _toggle_shield(is_enabled: bool):
	if is_enabled:
		self.visible = true
		self.collision_layer = old_collision_layer
	else:
		self.visible = false
		self.collision_layer = 0


func _on_health_system_hp_changed(hp, max_hp, difference):
	shield_hp_changed.emit(hp, max_hp, difference)
