extends Control

## A round map around the pilot: the fleet, enemies, asteroids and the rift, north up.
## What lies beyond its range stays pinned on its edge, toward where it is, a little faded.

## World distance from the pilot to the edge of the map
@export var world_range = 1600.0

const BACKGROUND_COLOR = Color(0.156863, 0.0509804, 0.215686, 0.75)
const BORDER_COLOR = Color(0.95, 0.55, 0.85, 0.6)
const VIEW_COLOR = Color(1.0, 1.0, 1.0, 0.2)
const CIVILIAN_COLOR = Color(1.0, 0.75, 0.92)
const MOTHERSHIP_COLOR = Color(1.0, 0.9, 0.5)
const PLAYER_COLOR = Color.WHITE
const ENEMY_COLOR = Color(1.0, 0.2, 0.25)
const ASTEROID_COLOR = Color(0.55, 0.75, 1.0)
const DRIFTING_ASTEROID_COLOR = Color(1.0, 0.6, 0.25)
const RIFT_COLOR = Color(0.8, 0.45, 1.0)
const ENEMY_BLINK_SPEED = 6.0
## Room left between the border and what is pinned on it
const EDGE_INSET = 3.0
## Opacity of what is pinned on the edge
const PINNED_ALPHA = 0.55
## Sizes of the dots, in screen pixels of the game's 480x270 resolution: they are drawn
## at the window's resolution, so that the small ones stay round
const CIVILIAN_RADIUS = 0.8
const ASTEROID_RADIUS = 1.2
const ENEMY_RADIUS = 1.5
const MOTHERSHIP_RADIUS = 2.0

var _time = 0.0

func _process(delta):
	_time += delta
	queue_redraw()

func _draw():
	var radius = minf(size.x, size.y) / 2.0
	var center = size / 2.0
	draw_circle(center, radius, BACKGROUND_COLOR, true, -1.0, true)
	draw_arc(center, radius - 0.5, 0.0, TAU, 64, BORDER_COLOR, 1.0, true)

	var world = WorldReference.current_world
	if world == null or not is_instance_valid(world) or not world.is_inside_tree():
		return
	var origin: Vector2 = world.player.global_position
	var map_scale = (radius - EDGE_INSET) / world_range

	_draw_view(world, center, origin, map_scale)

	for asteroid in get_tree().get_nodes_in_group("resources-deposit"):
		var color = DRIFTING_ASTEROID_COLOR if asteroid.is_in_group("drifting-asteroids") else ASTEROID_COLOR
		_draw_dot(center, (asteroid.global_position - origin) * map_scale, radius, ASTEROID_RADIUS, color)

	if world.wormhole.visible:
		var rift = _place(center, (world.wormhole.global_position - origin) * map_scale, radius)
		draw_arc(rift.point, 3.0, 0.0, TAU, 16, Color(RIFT_COLOR, PINNED_ALPHA if rift.pinned else 1.0), 1.5, true)

	var mothership: Node2D = null
	for ship in get_tree().get_nodes_in_group("flock"):
		if ship is MotherShip:
			mothership = ship
			continue
		_draw_dot(center, (ship.global_position - origin) * map_scale, radius, CIVILIAN_RADIUS, CIVILIAN_COLOR)
	if mothership != null:
		_draw_dot(center, (mothership.global_position - origin) * map_scale, radius, MOTHERSHIP_RADIUS, MOTHERSHIP_COLOR)

	var enemy_color = Color(ENEMY_COLOR, 0.75 + 0.25 * sin(_time * ENEMY_BLINK_SPEED))
	for enemy in get_tree().get_nodes_in_group("enemy"):
		if enemy is Node2D and not enemy.is_queued_for_deletion():
			_draw_dot(center, (enemy.global_position - origin) * map_scale, radius, ENEMY_RADIUS, enemy_color)

	_draw_player(center, world.player.rotation)

## Where the camera looks, as a faint frame
func _draw_view(world: AbstractWorld, center: Vector2, origin: Vector2, map_scale: float):
	var camera: Camera2D = world.camera
	var half_size = get_viewport().get_visible_rect().size / camera.zoom / 2.0 * map_scale
	var view_center = center + (camera.get_screen_center_position() - origin) * map_scale
	draw_rect(Rect2(view_center - half_size, half_size * 2.0), VIEW_COLOR, false, 1.0)

## A point of the map, pinned on its edge when beyond it: {point, pinned}
func _place(center: Vector2, offset: Vector2, radius: float) -> Dictionary:
	var limit = radius - EDGE_INSET
	var pinned = offset.length() > limit
	return {"point": center + offset.limit_length(limit), "pinned": pinned}

func _draw_dot(center: Vector2, offset: Vector2, radius: float, dot_radius: float, color: Color):
	var place = _place(center, offset, radius)
	if place.pinned:
		color.a *= PINNED_ALPHA
	draw_circle(place.point, dot_radius, color, true, -1.0, true)

## The pilot, at the center, as a small arrow toward where it heads
func _draw_player(center: Vector2, rotation_angle: float):
	var forward = Vector2.from_angle(rotation_angle)
	var side = forward.orthogonal()
	draw_colored_polygon(PackedVector2Array([
		center + forward * 3.5,
		center - forward * 2.5 + side * 2.5,
		center - forward * 1.0,
		center - forward * 2.5 - side * 2.5,
	]), PLAYER_COLOR)
