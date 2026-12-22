class_name CinematicFx

## Shots and explosions for cinematics: plain sprites moved by tweens, no collisions

const EXPLOSION_SCENE = preload("res://shared/explosion/Explosion.tscn")
const BULLET_SCENE = preload("res://cinematics/prologue/CinematicBullet.tscn")
const PLAYER_BULLET_COLOR = Color(1.25, 1.1, 0.3)
const ENEMY_BULLET_COLOR = Color(1, 0.42, 0.48)

## A shot flying straight for a while
static func fire(parent: Node2D, from: Vector2, angle: float, color: Color, speed: float, lifetime: float):
	var bullet = _make_bullet(parent, from, angle, color)
	var flight = bullet.create_tween()
	flight.tween_property(bullet, "position", from + Vector2.from_angle(angle) * speed * lifetime, lifetime)
	flight.tween_callback(bullet.queue_free)

## A shot reaching a point, on_arrival is called when it gets there
static func shoot_at(parent: Node2D, from: Vector2, to: Vector2, color: Color, duration: float, on_arrival: Callable):
	var bullet = _make_bullet(parent, from, (to - from).angle(), color)
	var flight = bullet.create_tween()
	flight.tween_property(bullet, "position", to, duration)
	flight.tween_callback(on_arrival)
	flight.tween_callback(bullet.queue_free)

static func explode(parent: Node2D, at: Vector2, explosion_scale: float):
	var explosion = EXPLOSION_SCENE.instantiate()
	explosion.position = at
	explosion.scale = Vector2.ONE * explosion_scale
	parent.add_child(explosion)

## The projectile sprite points up, it is turned to point where it flies
static func _make_bullet(parent: Node2D, from: Vector2, angle: float, color: Color) -> Sprite2D:
	var bullet: Sprite2D = BULLET_SCENE.instantiate()
	bullet.modulate = color
	bullet.position = from
	bullet.rotation = angle + PI / 2
	parent.add_child(bullet)
	return bullet
