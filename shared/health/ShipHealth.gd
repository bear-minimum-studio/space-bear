extends TextureProgressBar

## A ship's health bar: it shows up when the ship is hit, and fades away once HideTimer runs out.
## The fades start from wherever the bar is when it is hit again, so they are tweens.

@export var health_system: HealthSystem

const ANIMATION_IN_DURATION = 0.2
const ANIMATION_OUT_DURATION = 1.0

@onready var hide_timer: Timer = $HideTimer

## Stays on screen whatever the timer says, while the ship is selected
var _pinned = false
## One fade at a time: an older one would go on and take over once the new one is done
var _fade_tween: Tween

func show_temporarily():
	_fade_to(1.0, ANIMATION_IN_DURATION)
	hide_timer.start()

## Shows the bar right away, until unpin()
func pin():
	_pinned = true
	_set_opacity(1.0)

## Hides the bar right away, unless the ship was just hit
func unpin():
	_pinned = false
	if hide_timer.is_stopped():
		_set_opacity(0.0)

func _ready():
	_set_opacity(0.0)
	health_system.hp_changed.connect(_on_hp_changed)

func _on_hp_changed(health, max_health, _difference):
	self.max_value = max_health
	self.value = health
	show_temporarily()

func _on_hide_timer_timeout():
	if not _pinned:
		_fade_to(0.0, ANIMATION_OUT_DURATION)

func _set_opacity(opacity: float):
	_kill_fade()
	modulate.a = opacity

func _fade_to(opacity: float, duration: float):
	_kill_fade()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", opacity, duration)

func _kill_fade():
	if _fade_tween != null:
		_fade_tween.kill()
		_fade_tween = null
