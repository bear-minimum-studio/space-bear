extends Node2D

## The burning homeworld of the prologue. While the battle is on, fighters cross it
## shooting at each other and explosions light it up, at random.

const SHIP_SCENE = preload("res://cinematics/prologue/CinematicShip.tscn")

## Radius of the planet disc in its texture, in pixels
const PLANET_RADIUS = 225.0
const FIGHTER_TINT = Color(0.85, 0.75, 0.85)
## Size of a fighter in the distance, and how long it takes to come from there or go back
const FAR_SCALE = 0.2
const FAR_DURATION = 0.7

@export var battle_active = true
@export_group("Fighters")
## The looks of the fighters, with their flames
@export var defender_look: LayeredLook
@export var enemy_looks: Array[LayeredLook] = []

@onready var planet: Sprite2D = $Planet
@onready var battle: Node2D = $Battle

var _explosion_timer = 0.0
var _dogfighter_timer = 0.0

func _process(delta):
	if not battle_active:
		return
	_explosion_timer -= delta
	if _explosion_timer <= 0.0:
		_explosion_timer = randf_range(0.12, 0.4)
		CinematicFx.explode(planet, _random_point(), randf_range(0.3, 0.8))

	_dogfighter_timer -= delta
	if _dogfighter_timer <= 0.0:
		_dogfighter_timer = randf_range(0.25, 0.6)
		_spawn_dogfighter()

func big_explosion():
	CinematicFx.explode(planet, _random_point() * 0.6, 2.5)

## A point on the planet disc, in the planet's own space
func _random_point() -> Vector2:
	return Vector2.from_angle(randf() * TAU) * PLANET_RADIUS * 0.85 * sqrt(randf())

## A fighter crossing the planet, shooting, sometimes shot down
func _spawn_dogfighter():
	var is_enemy = randf() < 0.6
	var ship: CinematicShip = SHIP_SCENE.instantiate()
	var look: LayeredLook = enemy_looks.pick_random() if is_enemy else defender_look
	ship.texture = look.texture
	ship.flames.assign([look.overlay])
	ship.ship_scale = 1.2
	ship.is_enemy = is_enemy
	ship.modulate = FIGHTER_TINT

	var from = Vector2.from_angle(randf() * TAU) * randf_range(350, 600)
	var to = -from.rotated(randf_range(-0.6, 0.6))
	var duration = randf_range(2.5, 4.0)
	ship.position = from
	ship.rotation = (to - from).angle()
	battle.add_child(ship)

	var move = ship.create_tween()
	move.tween_property(ship, "position", to, duration)
	move.tween_callback(ship.queue_free)

	# Comes from the distance and goes back to it, instead of popping in and out of sight
	ship.scale = Vector2.ONE * FAR_SCALE
	ship.modulate.a = 0.0
	var depth = ship.create_tween()
	depth.tween_property(ship, "scale", Vector2.ONE, FAR_DURATION)
	depth.parallel().tween_property(ship, "modulate:a", 1.0, FAR_DURATION)
	depth.tween_interval(duration - 2.0 * FAR_DURATION)
	depth.tween_property(ship, "scale", Vector2.ONE * FAR_SCALE, FAR_DURATION)
	depth.parallel().tween_property(ship, "modulate:a", 0.0, FAR_DURATION)

	var color = CinematicFx.ENEMY_BULLET_COLOR if is_enemy else CinematicFx.PLAYER_BULLET_COLOR
	var shots = ship.create_tween().set_loops(int((duration - FAR_DURATION) / 0.3))
	shots.tween_interval(0.3)
	shots.tween_callback(func():
		CinematicFx.shoot(battle, ship.position, ship.rotation, color, 500.0, 250.0, _fighters(not is_enemy)))

	if randf() < 0.35:
		var death = ship.create_tween()
		death.tween_interval(duration * randf_range(0.3, 0.7))
		death.tween_callback(func():
			CinematicFx.explode(battle, ship.position, 0.7)
			ship.queue_free())

## The fighters of one side of the battle
func _fighters(enemies: bool) -> Array[CinematicShip]:
	var fighters: Array[CinematicShip] = []
	for node in battle.get_children():
		if node is CinematicShip and node.is_enemy == enemies:
			fighters.append(node)
	return fighters
