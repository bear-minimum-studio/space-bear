extends Node
class_name HurtAnimation

## Makes a node flash when it is hurt or healed. Set in the inspector what flashes, and whose health it follows:
## nothing to call then. Without a health system, call react() (see the bars of the HUD).

## Its hits and heals play the animation on their own
@export var health_system: HealthSystem
## What flashes: a sprite, or anything drawn
@export var target: CanvasItem
## How much the target swells for an instant when hit. 0: it only flashes
@export_range(0.0, 0.3, 0.01) var punch_ratio = 0.0

## How bright the sprite gets the instant it is hit: above 1, the modulate washes it out toward white
const HIT_FLASH = Color(2.4, 2.4, 2.4)
## The tint it goes through on its way back. Not red: red is for the enemies, a ship of the fleet
## under fire would look like one of them.
@export var hurt_tint = Color(1.6, 1.9, 1.6)

const FLASH_DURATION = 0.04
const RECOVER_DURATION = 0.14

## The tint of a heal. It multiplies the pink of the ships: their little green is pushed up to read as green
@export var heal_tint = Color(0.8, 3.2, 0.9)

## One color tween at a time: a ship hit by a burst of bullets flashes again from the start
## instead of piling up tweens that fight over its modulate
var _color_tween: Tween
var _punch_tween: Tween
## The scale the target rests at, taken before the first punch
var _rest_scale = Vector2.INF

func _ready():
	if health_system != null:
		health_system.hp_changed.connect(func(_health, _max_health, difference): react(difference))

## The health changed by that much
func react(difference: int):
	if difference < 0:
		animate_hurt()
	elif difference > 0:
		animate_heal()

## A white flash fading through hurt_tint
func animate_hurt():
	_restart_color_tween()
	target.modulate = HIT_FLASH
	_color_tween.tween_property(target, "modulate", hurt_tint, FLASH_DURATION)
	_color_tween.tween_property(target, "modulate", Color.WHITE, RECOVER_DURATION)
	if punch_ratio > 0.0:
		_punch()

## The target swells and shrinks back: a jolt that reads even when the flash is small on screen
func _punch():
	if _rest_scale == Vector2.INF:
		_rest_scale = target.scale
	if _punch_tween != null:
		_punch_tween.kill()
	target.scale = _rest_scale * (1.0 + punch_ratio)
	_punch_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_punch_tween.tween_property(target, "scale", _rest_scale, RECOVER_DURATION)

func animate_heal():
	_restart_color_tween()
	_color_tween.tween_property(target, "modulate", heal_tint, 0.1)
	_color_tween.tween_property(target, "modulate", Color.WHITE, 0.1)

func _restart_color_tween():
	if _color_tween != null:
		_color_tween.kill()
	_color_tween = create_tween()
