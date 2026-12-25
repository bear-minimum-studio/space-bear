extends Node
class_name SectorArrival

## The pilot's arrival in a sector: it drops out of light speed behind the fleet and streaks along it
## to its spot (see HyperspaceArrival), then the player takes over.
## After the prologue, the camera then pulls back for an establishing shot: the whole fleet,
## what lies ahead of it, and the game's title.

## The between-sectors screen, that the pilot comes out of
@export var level_change: Control
@export var title_card: Control
@export var sector_title: Control
## Hidden during the establishing shot, so that it looks like a movie: the HUD and the radar's arrows
@export var gameplay_ui: Array[CanvasItem] = []

@export_group("Flight")
## Speed left at the end, then the ship stabilizes before the player takes over
@export var exit_speed = 40.0
@export var stabilize_duration = 0.3
## The camera is zoomed out by that much during the flight, to show more of the fleet
@export var zoom_out = 0.7

@export_group("Establishing shot", "establishing")
@export var establishing_close_zoom = 1.6
@export var establishing_pull_back_duration = 3.0
@export var establishing_hold_duration = 1.6
@export var establishing_return_duration = 1.4
## Room around the fleet and the wormhole in the wide shot, in screen proportion
@export var establishing_margin = 0.85
## Top part of the screen left free for the title in the wide shot
@export var establishing_title_space = 0.3
## The wide shot shows what is around the fleet up to that distance from the mothership
@export var establishing_range = 1800.0

@export_group("Homecoming", "homecoming")
@export var homecoming_pull_back_duration = 3.5
## Time to look at the planet and at the other fleets
@export var homecoming_hold_duration = 4.0
@export var homecoming_return_duration = 2.0

var _world: AbstractWorld
## Where the pilot ends its flight, and the camera's zoom then
var _destination = Vector2.ZERO
var _zoom = Vector2.ONE

## Puts the pilot at the start of its flight, behind the fleet, before the sector shows up
func prepare(world: AbstractWorld):
	_world = world
	var player: Player = world.player
	player.start_scripted_flight()
	# Invulnerable while it went through the wormhole
	player.health_system.invulnerable = false
	var heading = (world.wormhole.global_position - player.global_position).normalized()
	player.rotation = heading.angle()
	player.shield.modulate.a = 0.0

	var fleet = get_tree().get_nodes_in_group(Groups.FLOCK)
	_destination = HyperspaceArrival.beside(player.global_position, heading, fleet)
	var origin = HyperspaceArrival.start_point(_destination, heading, fleet)
	HyperspaceArrival.prepare(player, player.sprites, origin)

	# The camera sticks to the pilot during the flight, zoomed out
	var camera: Camera2D = world.camera
	_zoom = camera.zoom
	camera.zoom = _zoom * zoom_out
	camera.position_smoothing_enabled = false
	camera.reset_smoothing()

## The warp screen sums up the last sector, then jumps into the new one while the pilot's flight starts
func reveal(sector_name: String):
	level_change.reveal()
	await level_change.jumped
	get_tree().paused = false
	await play(sector_name)

## The pilot streaks along the fleet and brakes at its spot, while the sector's name is announced big.
## The player gets control back once there.
func play(sector_name: String):
	sector_title.announce(sector_name)
	await _fly()

## The prologue ends on the warp screen: finish that warp into the first sector,
## the pilot comes out of a wormhole, then the camera pulls back to show
## the whole fleet and what lies ahead of it
func play_from_prologue(world: AbstractWorld):
	get_tree().paused = true
	# Nothing played yet: no summary, only the warp
	await level_change.cover_with("", "", 0, "", Color.WHITE, true)

	# Behind the warp screen: close on the pilot, no HUD, no control
	var camera: Camera2D = world.camera
	var initial_zoom = camera.zoom
	camera.zoom = initial_zoom * establishing_close_zoom
	for ui in gameplay_ui:
		ui.modulate.a = 0.0
	prepare(world)

	level_change.reveal(false)
	await level_change.jumped
	get_tree().paused = false
	# The sector is not announced: the game's title has the screen
	await _fly()
	world.player.controls_enabled = false
	await _play_establishing_shot(initial_zoom)
	world.player.controls_enabled = true

## No more HUD until the end: the fleet is safe, it is only about looking around
func hide_gameplay_ui():
	for ui in gameplay_ui:
		ui.modulate.a = 0.0

## Pulls back to the planet and all the fleets flying to it, then back to the pilot, who can fly along
func show_homecoming(world: Homecoming):
	await _pull_back(world)
	await get_tree().create_timer(homecoming_hold_duration, false).timeout
	await _move_camera(_zoom, Vector2.ZERO, homecoming_return_duration).finished
	world.player.controls_enabled = true

## The last look at the planet, that fades into the end screen
func leave_homecoming(world: Homecoming):
	await _pull_back(world)
	await world.fade_out()

func _pull_back(world: Homecoming):
	world.player.controls_enabled = false
	var shot = world.wide_shot.get_global_rect()
	var viewport_size = get_viewport().get_visible_rect().size
	var zoom = minf(viewport_size.x / shot.size.x, viewport_size.y / shot.size.y)
	await _move_camera(Vector2.ONE * zoom, shot.get_center() - world.player.global_position,
		homecoming_pull_back_duration).finished

func _move_camera(zoom: Vector2, focus_offset: Vector2, duration: float) -> Tween:
	var move = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move.tween_property(_world.camera, "zoom", zoom, duration)
	move.tween_property(_world.camera, "focus_offset", focus_offset, duration)
	return move

func _fly():
	var player: Player = _world.player
	var camera: Camera2D = _world.camera
	create_tween().tween_property(camera, "zoom", _zoom, HyperspaceArrival.DURATION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await HyperspaceArrival.play(player, player.sprites, _destination, _world)
	camera.position_smoothing_enabled = true

	# The pilot keeps a bit of momentum
	player.end_scripted_flight(Vector2.from_angle(player.rotation) * exit_speed)
	create_tween().tween_property(player.shield, "modulate:a", 1.0, 0.4)
	# Brakes while the controls are off
	await get_tree().create_timer(stabilize_duration, false).timeout
	player.controls_enabled = true

## Pulls back until the fleet and what is around it are on screen, the title shows up,
## then back to the pilot while the HUD comes in
func _play_establishing_shot(initial_zoom: Vector2):
	var camera: Camera2D = _world.camera
	var wide_shot = _establishing_shot_rect()
	var viewport_size = get_viewport().get_visible_rect().size
	var framed_height = viewport_size.y * (1.0 - establishing_title_space)
	var wide_zoom = minf(viewport_size.x / wide_shot.size.x, framed_height / wide_shot.size.y) * establishing_margin
	# Aim above the shot, so that it sits below the title
	var wide_center = wide_shot.get_center() - Vector2(0, viewport_size.y * establishing_title_space / 2.0 / wide_zoom)
	var pull_back = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pull_back.tween_property(camera, "zoom", Vector2.ONE * wide_zoom, establishing_pull_back_duration)
	pull_back.tween_property(camera, "focus_offset", wide_center - _world.player.global_position, establishing_pull_back_duration)
	pull_back.chain().tween_interval(establishing_hold_duration)
	get_tree().create_timer(establishing_pull_back_duration * 0.5).timeout.connect(
		title_card.play.bind(establishing_hold_duration + 0.6))
	await pull_back.finished

	var back = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	back.tween_property(camera, "zoom", initial_zoom, establishing_return_duration)
	back.tween_property(camera, "focus_offset", Vector2.ZERO, establishing_return_duration)
	for ui in gameplay_ui:
		back.tween_property(ui, "modulate:a", 1.0, 0.6).set_delay(establishing_return_duration * 0.6)
	await back.finished

## The fleet, plus the stranded ships, asteroids, enemies and wormhole close enough to it
func _establishing_shot_rect() -> Rect2:
	var center = _world.mother_ship.global_position
	var rect = Rect2(_world.player.global_position, Vector2.ZERO)
	for ship in get_tree().get_nodes_in_group(Groups.FLOCK):
		rect = rect.expand(ship.global_position)

	var surroundings = _world.asteroids.get_children() + _world.enemies.get_children() \
		+ get_tree().get_nodes_in_group(Groups.STRANDED)
	for node in surroundings:
		if node.global_position.distance_to(center) < establishing_range:
			rect = rect.expand(node.global_position)

	var wormhole = _world.wormhole
	if wormhole.visible and wormhole.global_position.distance_to(center) < establishing_range:
		var radius = wormhole.get_collision_size() * wormhole.scale.x
		rect = rect.merge(Rect2(wormhole.global_position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
	return rect
