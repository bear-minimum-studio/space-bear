@tool
extends Area2D
class_name Shield

const COLLISION_MARGIN = 10
## Scale of the sprite for a shield of size 1
const SPRITE_SCALE_PER_SIZE = 0.00837607

@onready var collision_shape_2d = $CollisionShape2D
@onready var health_system: HealthSystem = $HealthSystem
@onready var old_collision_layer = collision_layer
## Seconds without any hit before the recharge: each hit puts it off, until it has started.
## A broken shield stays down that long too.
@export_range(1.0, 30.0) var recharge_delay_seconds = 5.0
@onready var sprite_2d = $Sprite2D
## Breaking, coming back online and filling up are keyed in it
@onready var animation_player: AnimationPlayer = $AnimationPlayer
## How long a broken shield stays down
@onready var reboot_timer: Timer = $RebootTimer

@export var max_health = 20 :
	set(new_max_health):
		max_health = new_max_health
		_initialize_max_health()

@export_color_no_alpha var shield_color: Color = Color("#0096ff") :
	set(new_color):
		shield_color = new_color
		_update_shield_color()

@export var shield_size: float = 100.0 :
	set(new_shield_size):
		shield_size = new_shield_size
		_update_shield_size()


@export_group("Recharge")
## Time for an empty shield to fill up again, once it starts recharging. Hits take health away
## in the meantime, but don't stop it: it goes on until the shield is full, or broken.
@export_range(0.1, 30.0, 0.1, "suffix:s") var recharge_duration = 1.0
## Part of its health that a broken shield has as soon as it is back
@export_range(0.0, 1.0, 0.05) var reboot_health = 0.4
## Each hit makes the shield pop: at least this glow, more when hits keep coming
const HIT_FLASH_MIN_INTENSITY = 0.6
const HIT_FLASH_STEP = 0.17
const HIT_FLASH_RISE = 0.03
const HIT_FLASH_FALL = 0.25
## Once full again, a short glow, while it swells
const FULL_FLASH_INTENSITY = 0.6
## How much brighter the shield gets during a flash of full intensity
const FLASH_BRIGHTNESS = 1.2
## The glow of a broken shield, and of one back online, lasts as long as their animations
const BREAK_DURATION = 0.3
const REBOOT_DURATION = 0.45

signal shield_hp_changed(health: int, max_health: int, difference: int)

## False: everything goes through it, though it still shows
var hittable = true:
	set(new_hittable):
		hittable = new_hittable
		collision_layer = old_collision_layer if hittable and not _broken else 0

var _recharging = false
## Seconds left before the shield starts recharging, if nothing hits it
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
	# Out of the fight for a while, or broken: otherwise it does not recharge. Once it does, nothing stops it.
	if not _recharging:
		_recharge_wait = recharge_delay_seconds

	var current_intensity = sprite_2d.material.get_shader_parameter('hit_intensity')
	var intensity = clampf(current_intensity + HIT_FLASH_STEP, HIT_FLASH_MIN_INTENSITY, 1.0)
	_flash(intensity, HIT_FLASH_RISE, HIT_FLASH_FALL)

func _process(delta):
	if Engine.is_editor_hint() or _broken:
		return
	if health_system.is_full_hp():
		_recharging = false
		_recharge_wait = 0.0
		return
	if not _recharging:
		_recharge_wait -= delta
		if _recharge_wait > 0.0:
			return
		_start_recharging()

	_recharge_progress += delta * health_system.max_health / recharge_duration
	var points = floori(_recharge_progress)
	if points > 0:
		_recharge_progress -= points
		health_system.heal(points)
		if health_system.is_full_hp():
			_recharging = false
			_on_fully_recharged()

func _start_recharging():
	_recharging = true
	_recharge_wait = 0.0
	_recharge_progress = 0.0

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
	animation_player.play(&"full")

func _update_shield_size():
	if collision_shape_2d != null:
		collision_shape_2d.shape.radius = shield_size + COLLISION_MARGIN
	if sprite_2d != null:
		sprite_2d.scale = Vector2.ONE * shield_size * SPRITE_SCALE_PER_SIZE

func _initialize_max_health():
	if health_system != null:
		health_system.max_health = max_health

## Bursts out, stays down for a while, then grows back and recharges
func _on_dead():
	_broken = true
	self.collision_layer = 0
	_flash(1.0, 0.03, BREAK_DURATION)
	animation_player.play(&"break")
	await animation_player.animation_finished
	_toggle_shield(false)

	reboot_timer.start(recharge_delay_seconds)
	await reboot_timer.timeout
	_toggle_shield(true)
	animation_player.play(&"reboot")
	_flash(0.8, 0.05, REBOOT_DURATION)
	# Back online with some energy, then fills up. Not a sliver: the first bullet would break it again.
	_broken = false
	_start_recharging()
	health_system.revive(ceili(max_health * reboot_health))

func _toggle_shield(is_enabled: bool):
	if is_enabled:
		self.visible = true
		self.collision_layer = old_collision_layer if hittable else 0
	else:
		self.visible = false
		self.collision_layer = 0


func _on_health_system_hp_changed(hp, max_hp, difference):
	shield_hp_changed.emit(hp, max_hp, difference)
