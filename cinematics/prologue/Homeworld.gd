extends Node2D

## The burning homeworld of the prologue. While the battle is on, fighters cross it
## shooting at each other and explosions light it up, at random.

const SHIP_SCENE = preload("res://cinematics/prologue/CinematicShip.tscn")
const DEFENDER = [preload("res://npc/civilians/vaisseau_defense.png"), preload("res://npc/civilians/vaisseau_defense_flammes.png")]
const ENEMIES = [
	[preload("res://npc/enemies/bad_guy.png"), preload("res://npc/enemies/bad_guy_flammes.png")],
	[preload("res://npc/enemies/bad_guy_2.png"), preload("res://npc/enemies/bad_guy_2_flammes.png")],
	[preload("res://npc/enemies/bad_guy_3.png"), preload("res://npc/enemies/bad_guy_3_flammes.png")],
]

## Radius of the planet disc in its texture, in pixels
const PLANET_RADIUS = 225.0
const FIGHTER_TINT = Color(0.85, 0.75, 0.85)

@export var battle_active = true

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
	var textures = ENEMIES.pick_random() if is_enemy else DEFENDER
	var ship: CinematicShip = SHIP_SCENE.instantiate()
	ship.texture = textures[0]
	ship.flames.assign([textures[1]])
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

	var color = CinematicFx.ENEMY_BULLET_COLOR if is_enemy else CinematicFx.PLAYER_BULLET_COLOR
	var shots = ship.create_tween().set_loops(int(duration / 0.3))
	shots.tween_interval(0.3)
	shots.tween_callback(func(): CinematicFx.fire(battle, ship.position, ship.rotation, color, 500.0, 0.5))

	if randf() < 0.35:
		var death = ship.create_tween()
		death.tween_interval(duration * randf_range(0.3, 0.7))
		death.tween_callback(func():
			CinematicFx.explode(battle, ship.position, 0.7)
			ship.queue_free())
