@tool
extends Node2D
class_name CinematicShip

## A ship for cinematics: its sprite heading right, its flames, a slight bobbing.
## Not a gameplay ship: no physics, no collisions, it is moved by animations.

const ENEMY_RIM_MATERIAL = preload("res://shared/materials/EnemyRimMaterial.tres")
const ENEMY_FLAMES_MATERIAL = preload("res://shared/materials/EnemyFlamesMaterial.tres")
const BOB_AMPLITUDE = 3.0
const BOB_SPEED = 2.0
const RECOIL_DISTANCE = 5.0
const RECOIL_DURATION = 0.08
const HIT_FLASH_DURATION = 0.2
## How much of the sprite the hull takes, for the shots that touch it
const HULL_FILL = 0.8

@export var texture: Texture2D:
	set(value):
		texture = value
		_apply()
## One texture for still flames, several to cycle through
@export var flames: Array[Texture2D] = []:
	set(value):
		flames = value
		_apply()
@export var ship_scale := 1.5:
	set(value):
		ship_scale = value
		_apply()
## Enemies get the red of the gameplay enemies, and a light shadow to stand out on the burning planet
@export var is_enemy := false:
	set(value):
		is_enemy = value
		_apply()

@onready var hull: Node2D = $Hull
@onready var body: Sprite2D = $Hull/Body
@onready var halo = $Hull/Halo
@onready var flames_sprite: FlipbookSprite = $Hull/Flames

var _phase = 0.0
var _time = 0.0

func _ready():
	_phase = randf() * TAU
	_apply()

func _process(delta):
	if Engine.is_editor_hint():
		return
	_time += delta
	hull.position.y = sin(_time * BOB_SPEED + _phase) * BOB_AMPLITUDE

## Brief white flash when hit, on the hull: the ship keeps its own tint
func hit():
	hull.modulate = Color(3, 3, 3)
	hull.create_tween().tween_property(hull, "modulate", Color.WHITE, HIT_FLASH_DURATION)

## Where something going from a point to another (both global) touches the hull,
## Vector2.INF if it does not. The hull is an ellipse a bit smaller than the sprite.
func touched_at(from: Vector2, to: Vector2) -> Vector2:
	var radii = body.texture.get_size() * 0.5 * HULL_FILL
	var closest = Geometry2D.get_closest_point_to_segment(
		Vector2.ZERO, body.to_local(from) / radii, body.to_local(to) / radii)
	return body.to_global(closest * radii) if closest.length() <= 1.0 else Vector2.INF

## Small kick backward of the hull on each shot
func recoil():
	hull.position.x = -RECOIL_DISTANCE
	hull.create_tween().tween_property(hull, "position:x", 0.0, RECOIL_DURATION)

func _apply():
	if not is_node_ready():
		return
	body.texture = texture
	body.scale = Vector2.ONE * ship_scale
	body.material = ENEMY_RIM_MATERIAL if is_enemy else null
	halo.visible = is_enemy
	# Set again so that its size follows the new texture and scale
	halo.fit_to = body
	flames_sprite.material = ENEMY_FLAMES_MATERIAL if is_enemy else null
	flames_sprite.frames = flames
	flames_sprite.visible = not flames.is_empty()
	flames_sprite.scale = Vector2.ONE * ship_scale
