extends Node

# TODO: Maybe these should all be global helpers
# The functions don't use the tree and need to be plugged manually anyway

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
var _punched_sprite: Node2D
var _punched_sprite_scale: Vector2

## A white flash fading through hurt_tint
func animate_hurt(sprite: CanvasItem):
	_restart_color_tween()
	sprite.modulate = HIT_FLASH
	_color_tween.tween_property(sprite, "modulate", hurt_tint, FLASH_DURATION)
	_color_tween.tween_property(sprite, "modulate", Color.WHITE, RECOVER_DURATION)

## The node swells by that ratio and shrinks back: a jolt that reads even when the flash
## is small on screen. Always the same node for one HurtAnimation.
func punch(node: Node2D, ratio: float):
	# The scale it rests at is taken once, before any punch has touched it
	if _punched_sprite != node:
		_punched_sprite = node
		_punched_sprite_scale = node.scale
	if _punch_tween != null:
		_punch_tween.kill()
	node.scale = _punched_sprite_scale * (1.0 + ratio)
	_punch_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_punch_tween.tween_property(node, "scale", _punched_sprite_scale, RECOVER_DURATION)

func animate_hurt_opacity(sprite: Node):
	var tween = create_tween()
	tween.tween_property(sprite, "modulate:a", 0.5, 0.1)
	tween.tween_property(sprite, "modulate:a", 1, 0.1)

func animate_heal(sprite: Node):
	_restart_color_tween()
	_color_tween.tween_property(sprite, "modulate", heal_tint, 0.1)
	_color_tween.tween_property(sprite, "modulate", Color.WHITE, 0.1)

func _restart_color_tween():
	if _color_tween != null:
		_color_tween.kill()
	_color_tween = create_tween()
