extends Control

## A round map around the pilot: the fleet, its stranded ships, enemies, asteroids and the rift, north up.
## What lies beyond its range stays pinned on its edge, toward where it is, a little faded.

## World distance from the pilot to the edge of the map
@export var world_range = 1600.0

@export_group("Colors")
@export var view_color = Color(1.0, 1.0, 1.0, 0.2)
@export var civilian_color = Color(1.0, 0.75, 0.92)
@export var mothership_color = Color(1.0, 0.9, 0.5)
@export var player_color = Color.WHITE
@export var enemy_color = Color(1.0, 0.2, 0.25)
@export var asteroid_color = Color(0.62, 0.6, 0.72)
@export var drifting_asteroid_color = Color(0.95, 0.9, 0.85)
@export var rift_color = Color(0.8, 0.45, 1.0)
## Ships of the fleet waiting for the pilot to bring them back: they blink
@export var stranded_color = Color(0.55, 1.0, 0.85)

var background_color = Palette.color(&"night", 0.75)
var border_color = Palette.color(&"light_pink", 0.6)
var turret_color = Palette.color(&"turret")
var shield_color = Palette.color(&"shield")
var heal_color = Palette.color(&"heal")

const STRANDED_BLINK_SPEED = 4.0
const STRANDED_RADIUS = 1.2
const ENEMY_BLINK_SPEED = 6.0
## Room left between the border and what is pinned on it
const EDGE_INSET = 3.0
## Opacity of what is pinned on the edge
const PINNED_ALPHA = 0.55
## Sizes of the dots, in screen pixels of the game's 480x270 resolution: they are drawn
## at the window's resolution, so that the small ones stay round
const CIVILIAN_RADIUS = 0.6
const TRANSPORT_RADIUS = 1.3
## A ship upgraded once (turret, shield, heal), then upgraded again
const SMALL_SPECIALIST_RADIUS = 1.0
const SPECIALIST_RADIUS = 1.5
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
	draw_circle(center, radius, background_color, true, -1.0, true)
	draw_arc(center, radius - 0.5, 0.0, TAU, 64, border_color, 1.0, true)

	var world = WorldReference.world_in_play()
	if world == null:
		return
	var origin: Vector2 = world.player.global_position
	var map_scale = (radius - EDGE_INSET) / world_range

	_draw_view(world, center, origin, map_scale)

	for asteroid in get_tree().get_nodes_in_group(Groups.RESOURCES_DEPOSIT):
		var color = drifting_asteroid_color if asteroid.is_in_group(Groups.DRIFTING_ASTEROIDS) else asteroid_color
		_draw_dot(center, (asteroid.global_position - origin) * map_scale, radius, ASTEROID_RADIUS, color)

	if world.wormhole.visible:
		var rift = _place(center, (world.wormhole.global_position - origin) * map_scale, radius)
		draw_arc(rift.point, 3.0, 0.0, TAU, 16, Color(rift_color, PINNED_ALPHA if rift.pinned else 1.0), 1.5, true)

	var stranded_color = Color(stranded_color, 0.6 + 0.4 * sin(_time * STRANDED_BLINK_SPEED))
	for ship in get_tree().get_nodes_in_group(Groups.STRANDED):
		_draw_dot(center, (ship.global_position - origin) * map_scale, radius, STRANDED_RADIUS, stranded_color)

	var mothership: Node2D = null
	# The bigger dots on top, so that the few upgraded ships stand out among the civilians
	var ships = []
	for ship in get_tree().get_nodes_in_group(Groups.FLOCK):
		if ship is MotherShip:
			mothership = ship
		else:
			ships.append([ship, _ship_look(ship)])
	ships.sort_custom(func(a, b): return a[1][1] < b[1][1])
	for entry in ships:
		_draw_dot(center, (entry[0].global_position - origin) * map_scale, radius, entry[1][1], entry[1][0])
	if mothership != null:
		_draw_dot(center, (mothership.global_position - origin) * map_scale, radius, MOTHERSHIP_RADIUS, mothership_color)

	var enemy_color = Color(enemy_color, 0.75 + 0.25 * sin(_time * ENEMY_BLINK_SPEED))
	for enemy in get_tree().get_nodes_in_group(Groups.ENEMY):
		if enemy is Node2D and not enemy.is_queued_for_deletion():
			_draw_dot(center, (enemy.global_position - origin) * map_scale, radius, ENEMY_RADIUS, enemy_color)

	_draw_player(center, world.player.rotation)

## Where the camera looks, as a faint frame
func _draw_view(world: AbstractWorld, center: Vector2, origin: Vector2, map_scale: float):
	var camera: Camera2D = world.camera
	var half_size = get_viewport().get_visible_rect().size / camera.zoom / 2.0 * map_scale
	var view_center = center + (camera.get_screen_center_position() - origin) * map_scale
	draw_rect(Rect2(view_center - half_size, half_size * 2.0), view_color, false, 1.0)

## [color, radius] of a ship of the fleet: its color tells what it does, its size how far it was upgraded
func _ship_look(ship: Node) -> Array:
	if not ship is AbstractCivilianShip:
		return [civilian_color, CIVILIAN_RADIUS]
	match ship.ship_model:
		ShipCatalog.ShipModels.TRANSPORT:
			return [civilian_color, TRANSPORT_RADIUS]
		ShipCatalog.ShipModels.SMALL_TURRET:
			return [turret_color, SMALL_SPECIALIST_RADIUS]
		ShipCatalog.ShipModels.DOUBLE_TURRET, ShipCatalog.ShipModels.LASER_TURRET, ShipCatalog.ShipModels.SUPER_BULLET_TURRET, \
				ShipCatalog.ShipModels.DOUBLE_TURRET_2, ShipCatalog.ShipModels.LASER_TURRET_2, ShipCatalog.ShipModels.SUPER_BULLET_TURRET_2, \
				ShipCatalog.ShipModels.MISSILE, ShipCatalog.ShipModels.MISSILE_2, \
				ShipCatalog.ShipModels.CRUISER, ShipCatalog.ShipModels.CRUISER_2:
			return [turret_color, SPECIALIST_RADIUS]
		ShipCatalog.ShipModels.SMALL_SHIELD, ShipCatalog.ShipModels.SMALL_SHIELD_2:
			return [shield_color, SMALL_SPECIALIST_RADIUS]
		ShipCatalog.ShipModels.SHIELD, ShipCatalog.ShipModels.SHIELD_2:
			return [shield_color, SPECIALIST_RADIUS]
		ShipCatalog.ShipModels.SMALL_HEAL, ShipCatalog.ShipModels.SMALL_HEAL_2:
			return [heal_color, SMALL_SPECIALIST_RADIUS]
		ShipCatalog.ShipModels.HEAL, ShipCatalog.ShipModels.HEAL_2:
			return [heal_color, SPECIALIST_RADIUS]
	return [civilian_color, CIVILIAN_RADIUS]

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
	]), player_color)
