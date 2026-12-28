class_name WarpArrival

## A ship coming out of a small wormhole, like out of a hyperspace jump:
## the wormhole opens behind where the ship is headed, the ship shoots out of it
## as a glowing streak, takes its shape back while slowing down, and the wormhole closes.

const PORTAL_SCENE = preload("res://world/wormhole/Wormhole.tscn")
const PORTAL_SCALE = 0.22
## How far behind its destination the ship comes out
const DISTANCE = 260.0
const OPEN_DURATION = 0.8
## The ship shoots out at full speed and slows down until the end of it
const EMERGE_DURATION = 1.2
const CLOSE_DURATION = 1.0
## Coming out, the ship is a streak of light stretched along its way,
## and takes its shape back as it slows down
const STREAK_STRETCH = Vector2(2.6, 0.25)
const STREAK_DURATION = 0.45
const GLOW = 3.0
const GLOW_DURATION = 0.8

## Brings a ship in play that way: it can't act nor be hurt until it is out.
## Returns false if it was gone before the end.
static func bring_in(ship: AbstractShip, destination: Vector2, parent: Node) -> bool:
	ship.take_out_of_play()
	ship.visible = true
	await play(ship, ship, destination, parent)
	if not is_instance_valid(ship):
		return false
	ship.put_in_play()
	return true

## Plays the whole arrival and returns once the ship is out, at its destination.
## `ship` moves from the wormhole to `destination`, heading along its rotation (+x).
## `visual` is what gets stretched and glows: the ship itself, or its sprites only.
## It is hidden until the ship comes out, and ends at `visual_scale`.
static func play(ship: Node2D, visual: CanvasItem, destination: Vector2, parent: Node, visual_scale := Vector2.ONE):
	var heading = Vector2.from_angle(ship.global_rotation)
	var origin = destination - heading * DISTANCE
	ship.global_position = origin
	visual.scale = Vector2.ZERO

	var portal = PORTAL_SCENE.instantiate()
	portal.monitoring = false
	portal.monitorable = false
	portal.scale = Vector2.ZERO
	portal.modulate.a = 0.0
	parent.add_child(portal)
	portal.global_position = origin

	var opening = portal.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	opening.tween_property(portal, "scale", Vector2.ONE * PORTAL_SCALE, OPEN_DURATION)
	opening.tween_property(portal, "modulate:a", 1.0, OPEN_DURATION * 0.5)
	await opening.finished
	if not is_instance_valid(ship):
		portal.queue_free()
		return

	visual.scale = visual_scale * STREAK_STRETCH
	visual.modulate = Color.WHITE * GLOW
	# Driven by the parent: the ship itself may be paused while it comes out
	var emerging = parent.create_tween().set_parallel()
	emerging.tween_property(ship, "global_position", destination, EMERGE_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	emerging.tween_property(visual, "scale", visual_scale, STREAK_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	emerging.tween_property(visual, "modulate", Color.WHITE, GLOW_DURATION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# The wormhole starts closing as soon as the ship is out
	var closing = portal.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	closing.tween_interval(EMERGE_DURATION * 0.3)
	closing.chain().tween_property(portal, "scale", Vector2.ZERO, CLOSE_DURATION)
	closing.tween_property(portal, "modulate:a", 0.0, CLOSE_DURATION)
	closing.chain().tween_callback(portal.queue_free)
	await emerging.finished
