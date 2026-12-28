extends AbstractWorld
class_name Homecoming

## The end of the journey: no enemies, no wormhole, but the other bear fleets, all flying to the same big planet.
## The wormhole of the scene is hidden: its place, on the planet, only gives the fleet its route.
## Game plays it after the last sector, then shows the end screen (see SectorArrival for the camera).

## The mothership is close to the planet
signal arrived

## How close to the center of the planet
@export var arrival_distance = 1900.0
## The fleet flies that much faster than in a sector: nothing to wait for anymore
@export var speed_boost = 2.0
## Said by the ships of the other fleets that are on screen, one at a time
@export var greetings: Array[String] = []

@onready var planet: Node2D = $Planet
@onready var convoys: Node2D = $Convoys
## What the wide shots show
@onready var wide_shot: ReferenceRect = $WideShot
@onready var fade_animation: AnimationPlayer = $Fade/AnimationPlayer

## Greetings are only for ships this far from the edges of the screen, in screen proportion
const GREETING_MARGIN = 0.15

var has_arrived = false
var _next_greeting = 0
var _last_greeter: Node2D

func _ready():
	super()
	wormhole.close()
	wormhole.visible = false
	mother_ship.boost_speed(speed_boost)
	# Still calling to battle stations from the last sector
	var last_words = mother_ship.get_node_or_null("UI/SpeechBubble")
	if last_words != null:
		last_words.queue_free()

func has_wormhole_ahead() -> bool:
	return false

func _physics_process(_delta):
	if not has_arrived and mother_ship.global_position.distance_to(planet.global_position) < arrival_distance:
		has_arrived = true
		arrived.emit()

func speaker(speaker_name: String) -> Node2D:
	return $Convoys/Mothership1 if speaker_name == "Admiral" else super(speaker_name)

func fade_out():
	fade_animation.play(&"fade_out")
	await fade_animation.animation_finished

## Called by the timer of the scene. Not in the wide shots: the bubbles would be too small to be read.
func _on_greeting_timer_timeout():
	if greetings.is_empty() or not player.controls_enabled:
		return
	var screen = camera.get_canvas_transform().affine_inverse() * get_viewport_rect()
	screen = screen.grow_individual(-screen.size.x * GREETING_MARGIN, -screen.size.y * GREETING_MARGIN,
		-screen.size.x * GREETING_MARGIN, -screen.size.y * GREETING_MARGIN)
	var ships = convoys.find_children("*", "CinematicShip").filter(func(ship):
		return ship != _last_greeter and screen.has_point(ship.global_position))
	if ships.is_empty():
		return
	_last_greeter = ships.pick_random()
	var bubble = SpeechBubble.say(_last_greeter, greetings[_next_greeting])
	# Upright and above the ship, whichever way it flies
	bubble.global_rotation = 0.0
	bubble.global_position = _last_greeter.global_position + Vector2.UP * _last_greeter.body.texture.get_height() \
		* _last_greeter.ship_scale * 0.4
	_next_greeting = (_next_greeting + 1) % greetings.size()
