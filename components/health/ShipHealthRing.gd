extends Node2D

## Two rings around a ship: its health, and its shield outside it.
## They show up when the ship or its shield is hit, stay while either is not full,
## and fade away once HideTimer runs out after both are full again.
## Below low_health_ratio, the health ring pulses.

@export var health_system: HealthSystem
## Leave empty for a ship without a shield: the shield ring is then hidden
@export var shield: Shield
@export_range(0.0, 1.0, 0.05) var low_health_ratio = 0.3
@export var low_health_tint = Color(1.0, 0.25, 0.3)

const FADE_IN_DURATION = 0.15
const FADE_OUT_DURATION = 0.8
const LOW_HEALTH_PULSE_DURATION = 0.35

@onready var health_ring: TextureProgressBar = $Health
@onready var shield_ring: TextureProgressBar = $Shield
@onready var hide_timer: Timer = $HideTimer
@onready var normal_health_tint = health_ring.tint_progress

var _fade_tween: Tween
var _low_health_tween: Tween

func _ready():
	modulate.a = 0
	shield_ring.visible = shield != null
	health_system.hp_changed.connect(_on_hp_changed)
	if shield:
		shield.shield_hp_changed.connect(_on_shield_hp_changed)

func _on_hp_changed(health, max_health, difference):
	health_ring.max_value = max_health
	health_ring.value = health
	_update_low_health_warning(float(health) / float(max_health))
	if health <= 0:
		_fade(0, FADE_OUT_DURATION)
		hide_timer.stop()
	elif difference != 0:
		_show()

func _on_shield_hp_changed(shield_hp, shield_max_hp, difference):
	shield_ring.max_value = shield_max_hp
	shield_ring.value = shield_hp
	if difference != 0 and health_ring.value > 0:
		_show()

## Shown at once, and hidden later only when health and shield are both full
func _show():
	_fade(1, FADE_IN_DURATION)
	var all_full = health_ring.value >= health_ring.max_value \
		and (shield == null or shield_ring.value >= shield_ring.max_value)
	if all_full:
		hide_timer.start()
	else:
		hide_timer.stop()

func _on_hide_timer_timeout():
	_fade(0, FADE_OUT_DURATION)

## A tween, so that a fade starts from wherever the rings are
func _fade(alpha: float, duration: float):
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", alpha, duration)

func _update_low_health_warning(ratio: float):
	var is_low = ratio > 0 and ratio <= low_health_ratio
	if is_low == (_low_health_tween != null):
		return

	if _low_health_tween:
		_low_health_tween.kill()
		_low_health_tween = null
	health_ring.tint_progress = normal_health_tint
	if is_low:
		_low_health_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		_low_health_tween.tween_property(health_ring, "tint_progress", low_health_tint, LOW_HEALTH_PULSE_DURATION)
		_low_health_tween.tween_property(health_ring, "tint_progress", normal_health_tint, LOW_HEALTH_PULSE_DURATION)
