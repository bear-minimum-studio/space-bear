class_name CinematicFx

## Shots and explosions for cinematics: plain sprites, no physics

const EXPLOSION_SCENE = preload("res://shared/explosion/Explosion.tscn")
const BULLET_SCENE = preload("res://cinematics/prologue/CinematicBullet.tscn")
const PLAYER_BULLET_COLOR = Color(1.25, 1.1, 0.3)
const ENEMY_BULLET_COLOR = Color(1, 0.42, 0.48)

## A shot flying straight, that blows up on the first of the targets it touches.
## The projectile sprite points up, it is turned to point where it flies.
static func shoot(parent: Node2D, from: Vector2, angle: float, color: Color, speed: float, max_distance: float,
		targets: Array[CinematicShip]) -> CinematicBullet:
	var bullet: CinematicBullet = BULLET_SCENE.instantiate()
	bullet.modulate = color
	bullet.position = from
	bullet.rotation = angle + PI / 2
	bullet.velocity = Vector2.from_angle(angle) * speed
	bullet.max_distance = max_distance
	bullet.targets = targets
	parent.add_child(bullet)
	return bullet

static func explode(parent: Node2D, at: Vector2, explosion_scale: float):
	var explosion = EXPLOSION_SCENE.instantiate()
	explosion.position = at
	explosion.scale = Vector2.ONE * explosion_scale
	parent.add_child(explosion)
