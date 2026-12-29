extends Camera2D
class_name GameCamera

@export var focus_zoom_animation_speed = 0.2
@export var focus_zoom_animation_value = 1.5

@onready var initial_zoom = self.zoom
@onready var focus_zoom_animation_relative_value = initial_zoom * focus_zoom_animation_value
@onready var focus_zoom_animation_vector = focus_zoom_animation_relative_value * Vector2.ONE

## Where the ship being upgraded goes on the screen, from its top left corner (0) to the bottom right one (1):
## on the left, the menu is on the right, and high enough for the details of the upgrade under it
@export var upgrade_screen_place = Vector2(0.27, 0.28)
## How much of the height of the screen it takes, as far as the zoom allows: the small ships get closer
@export_range(0.05, 1.0, 0.05) var upgrade_ship_height = 0.3
## The closest zoom on it. The widest is focus_zoom_animation_value.
@export var upgrade_max_zoom_value = 3.0
## Where the one who speaks in a dialogue goes on the screen, above the text, and how close the camera gets
@export var speaker_screen_place = Vector2(0.5, 0.42)
@export var speaker_zoom_value = 1.8
const SCREEN_CENTER = Vector2(0.5, 0.5)

## Screen shake, in screen pixels. It fades out quickly.
const MAX_SHAKE = 22.0
const SHAKE_FADE = 7.0
## What happens further from the camera than this, in world units, does not shake the screen
const SHAKE_RANGE = 2500.0

## Where the camera looks, relative to the player. Animate this rather than `offset`,
## which also carries the shake.
var focus_offset = Vector2.ZERO
var _shake = 0.0

func _ready():
	Events.closing_ship_upgrades.connect(_on_closing_ship_upgrades)
	Events.opening_ship_upgrades.connect(_on_opening_ship_upgrades)

var do_focus_on_node_animation = false
var selected_focused_node = null
var _focus_screen_place = SCREEN_CENTER
var _focus_zoom: Vector2
var _return_tween: Tween

## Shakes the screen, adding up with the shakes already going on
func add_shake(screen_pixels: float):
	_shake = minf(_shake + screen_pixels, MAX_SHAKE)

## Something shakes the screen from where it is: the closer, the stronger. With a higher falloff,
## the shake drops faster with the distance. Does nothing under another camera, as in the cinematics.
static func shake_from(source: Node2D, screen_pixels: float, falloff := 1.0):
	var camera = source.get_viewport().get_camera_2d() as GameCamera
	if camera == null:
		return
	var distance = camera.get_screen_center_position().distance_to(source.global_position)
	camera.add_shake(screen_pixels * pow(clampf(1.0 - distance / SHAKE_RANGE, 0.0, 1.0), falloff))

func _process(delta):
	_update_shake(delta)
	_update_focus(delta)

## Follows the focused node smoothly. The node moves, so the camera eases toward it
## every frame, at the pace a focus_zoom_animation_speed tween would have.
func _update_focus(delta: float):
	if not do_focus_on_node_animation:
		return
	if not is_instance_valid(selected_focused_node):
		# The ship was destroyed while in focus: stay where we are
		do_focus_on_node_animation = false
		return

	var target_offset = selected_focused_node.global_position - (self.get_screen_center_position() - self.offset)
	target_offset += (SCREEN_CENTER - _focus_screen_place) * get_viewport_rect().size / _focus_zoom
	var weight = 1.0 - exp(-delta / focus_zoom_animation_speed)
	focus_offset = focus_offset.lerp(target_offset, weight)
	zoom = zoom.lerp(_focus_zoom, weight)

func _on_opening_ship_upgrades(ship: AbstractShip):
	do_focus_animation(ship, upgrade_screen_place, _zoom_to_see(ship))

func _zoom_to_see(ship: AbstractShip) -> Vector2:
	var ship_size = ship.ship.get_rect().size * ship.ship.scale
	var fitting_zoom = get_viewport_rect().size.y * upgrade_ship_height / maxf(ship_size.x, ship_size.y)
	return Vector2.ONE * clampf(fitting_zoom, focus_zoom_animation_vector.x, initial_zoom.x * upgrade_max_zoom_value)

func _on_closing_ship_upgrades():
	release_focus()

## In a dialogue, the camera rushes to the one who speaks
func focus_on_speaker(speaker: Node2D):
	do_focus_animation(speaker, speaker_screen_place, initial_zoom * speaker_zoom_value)

## Back to the pilot. Waits until it is there.
func release_focus():
	do_focus_on_node_animation = false

	_kill_return_tween()
	_return_tween = create_tween().set_parallel().set_ease(Tween.EASE_IN_OUT)
	_return_tween.tween_property(self, "focus_offset", Vector2.ZERO, focus_zoom_animation_speed)
	_return_tween.tween_property(self, "zoom", initial_zoom, focus_zoom_animation_speed)
	await _return_tween.finished

func do_focus_animation(node: Node2D, screen_place := SCREEN_CENTER, focus_zoom: Vector2 = focus_zoom_animation_vector):
	# The focus takes over a camera still going back from the previous one
	_kill_return_tween()
	do_focus_on_node_animation = true
	selected_focused_node = node
	_focus_screen_place = screen_place
	_focus_zoom = focus_zoom

func _kill_return_tween():
	if _return_tween != null:
		_return_tween.kill()
		_return_tween = null

func _update_shake(delta: float):
	_shake *= exp(-SHAKE_FADE * delta)
	if _shake < 0.2:
		_shake = 0.0
	var shake_offset = Vector2.from_angle(randf() * TAU) * _shake / zoom.x
	offset = focus_offset + shake_offset
