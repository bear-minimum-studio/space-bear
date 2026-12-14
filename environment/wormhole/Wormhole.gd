extends Area2D

const CLOSED_SCALE = 0.3
const CLOSED_OPACITY = 0.6
const OPEN_DURATION = 1.5
## Each swallowed ship swells the wormhole a bit, up to a limit, and the swell fades away.
## Only the sprites swell: the collision shape and the particles keep their size.
const SWELL_PER_SHIP = 0.04
const MAX_SWELL = 0.12
## How fast the swell fades, and how fast the sprites follow it, per second
const SWELL_DECAY = 0.15
const SWELL_SMOOTHING = 8.0

## A ship of the fleet (not the player) reached the wormhole
signal ship_entered(ship: Node2D)

@onready var collision_shape_2d = $CollisionShape2D
@onready var swelling_sprites: Array[Node2D] = [$SpriteContainer, $HoleContainer]

var is_open = true
var _enabled = false
var _swell_target = 0.0
var _swell = 0.0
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

## Swells a bit when it swallows a ship
func pulse():
	if not is_open:
		return
	_swell_target = minf(_swell_target + SWELL_PER_SHIP, MAX_SWELL)

func _process(delta):
	if _swell_target == 0.0 and _swell == 0.0:
		return
	_swell_target = move_toward(_swell_target, 0.0, SWELL_DECAY * delta)
	_swell = lerpf(_swell, _swell_target, 1.0 - exp(-SWELL_SMOOTHING * delta))
	if _swell_target == 0.0 and _swell < 0.001:
		_swell = 0.0
	for sprite in swelling_sprites:
		sprite.scale = Vector2.ONE * (1.0 + _swell)

func get_collision_size():
	return collision_shape_2d.shape.radius
