extends Area2D

const CLOSED_SCALE = 0.3
const CLOSED_OPACITY = 0.6
const OPEN_DURATION = 1.5
const PULSE_SCALE = 1.08
const PULSE_DURATION = 0.25

## A ship of the fleet (not the player) reached the wormhole
signal ship_entered(ship: Node2D)

@onready var collision_shape_2d = $CollisionShape2D

var is_open = true
var _enabled = false
var _pulse_tween: Tween
func _ready():
	# Stupid hack because somehow when changing levels the wormhole
	# detects collisions again. This is probably fixable in a cleaner way but
	# this shitty hack will have no impact.
	await get_tree().create_timer(2, false).timeout
	_enabled = true

func _on_body_entered(body):
	if not _enabled:
		return

	if body is Player:
		Events.player_reached_wormhole.emit()
	else:
		ship_entered.emit(body)

## A closed wormhole is a small unstable rift: the convoy heads for it but cannot go through
func close():
	is_open = false
	scale = Vector2.ONE * CLOSED_SCALE
	modulate.a = CLOSED_OPACITY
	set_deferred("monitoring", false)

## Grows into a full wormhole, which the convoy can go through once it is open
func open():
	var tween = create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE, OPEN_DURATION)
	tween.parallel().tween_property(self, "modulate:a", 1.0, OPEN_DURATION * 0.4)
	await tween.finished
	monitoring = true
	is_open = true

## A short swell when it swallows a ship
func pulse():
	if not is_open:
		return
	if _pulse_tween:
		_pulse_tween.kill()
	scale = Vector2.ONE * PULSE_SCALE
	_pulse_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_pulse_tween.tween_property(self, "scale", Vector2.ONE, PULSE_DURATION)

func get_collision_size():
	return collision_shape_2d.shape.radius
