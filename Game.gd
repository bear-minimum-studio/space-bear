extends Node2D

@onready var world: Node2D
@onready var civilians_left = $CanvasLayer/HUD/TopLeft/VBox/CiviliansLeft
@onready var game_over = $CanvasLayer/GameOver
@onready var level_end = $CanvasLayer/LevelEnd
@onready var level_change = $CanvasLayer/LevelChange
@onready var sector_info = $CanvasLayer/HUD/TopMiddle/SectorInfo
@onready var title_card = $CanvasLayer/TitleCard
## Hidden during the establishing shot, so that it looks like a movie
@onready var gameplay_ui: Array[CanvasItem] = [$CanvasLayer/HUD, $CanvasLayer/UpgradeHint]

## Establishing shot of the first sector, after the prologue
const ESTABLISHING_CLOSE_ZOOM = 1.6
const ESTABLISHING_PULL_BACK_DURATION = 3.0
const ESTABLISHING_HOLD_DURATION = 1.6
const ESTABLISHING_RETURN_DURATION = 1.4
## Room around the fleet and the wormhole in the wide shot, in screen proportion
const ESTABLISHING_MARGIN = 0.85
## Top part of the screen left free for the title in the wide shot
const ESTABLISHING_TITLE_SPACE = 0.3
## The wide shot shows what is around the fleet up to that distance from the mothership
const ESTABLISHING_RANGE = 1800.0

## The pilot comes out of a small wormhole at the start of every sector
const ARRIVAL_PORTAL_SCENE = preload("res://environment/wormhole/Wormhole.tscn")
const ARRIVAL_PORTAL_SCALE = 0.22
## Where the portal opens, behind the pilot's starting spot
const ARRIVAL_DISTANCE = 260.0
const ARRIVAL_OPEN_DURATION = 0.8
## The pilot shoots out at full speed and slows down until the end of it
const ARRIVAL_EMERGE_DURATION = 1.2
const ARRIVAL_CLOSE_DURATION = 1.0
## Coming out, the ship is a streak of light stretched along its way,
## and takes its shape back as it slows down
const ARRIVAL_STREAK_STRETCH = Vector2(2.6, 0.25)
const ARRIVAL_STREAK_DURATION = 0.45
const ARRIVAL_GLOW = 3.0
const ARRIVAL_GLOW_DURATION = 0.8
## Speed left at the end, then the ship stabilizes before the player takes over
const ARRIVAL_EXIT_SPEED = 40.0
const ARRIVAL_STABILIZE_DURATION = 0.3

@export var worlds : Array[PackedScene] = []

var current_world = 0
var _civilians_at_sector_start = 0

func _ready():
	Engine.time_scale = 1.0

	# Create a new world
	var new_world_scene = worlds[current_world]
	var new_world = new_world_scene.instantiate()
	self.add_child(new_world)
	world = new_world
	
	Events.dead_ship.connect(_on_dead_civilian)
	Events.game_over.connect(_on_game_over)
	Events.restart.connect(_on_restart)
	_civilians_at_sector_start = _count_civilians()
	_update_text(_civilians_at_sector_start)
	
	Events.convoy_reached_wormhole.connect(_on_convoy_reached_wormhole)
	Events.player_reached_wormhole.connect(_on_player_reached_wormhole)

	sector_info.set_sector_number(current_world + 1)
	if Prologue.consume_pending_warp():
		await _arrive_from_prologue()
	else:
		_prepare_arrival()
		await _play_arrival()
	sector_info.show_sector_objectives(world)
	world.start_sector()
	Events.game_ready.emit()

## The prologue ends on the warp screen: finish that warp into sector 1,
## the pilot comes out of a wormhole, then the camera pulls back to show
## the whole fleet and what lies ahead of it
func _arrive_from_prologue():
	get_tree().paused = true
	await level_change.cover_with("Escaped from Ursa Prime", "Warping to sector 1",
		_civilians_at_sector_start, "Our homeworld is lost", level_change.LOSS_COLOR, true)

	# Behind the warp screen: close on the pilot, no HUD, no control
	var camera: Camera2D = world.camera
	var player: Node2D = world.player
	var initial_zoom = camera.zoom
	camera.zoom = initial_zoom * ESTABLISHING_CLOSE_ZOOM
	for ui in gameplay_ui:
		ui.modulate.a = 0.0
	_prepare_arrival()

	await level_change.reveal()
	get_tree().paused = false
	await _play_arrival()
	player.controls_enabled = false

	# Pull back until the fleet and what is around it are on screen, the title shows up
	var wide_shot = _establishing_shot_rect()
	var viewport_size = get_viewport().get_visible_rect().size
	var framed_height = viewport_size.y * (1.0 - ESTABLISHING_TITLE_SPACE)
	var wide_zoom = minf(viewport_size.x / wide_shot.size.x, framed_height / wide_shot.size.y) * ESTABLISHING_MARGIN
	# Aim above the shot, so that it sits below the title
	var wide_center = wide_shot.get_center() - Vector2(0, viewport_size.y * ESTABLISHING_TITLE_SPACE / 2.0 / wide_zoom)
	var pull_back = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pull_back.tween_property(camera, "zoom", Vector2.ONE * wide_zoom, ESTABLISHING_PULL_BACK_DURATION)
	pull_back.tween_property(camera, "focus_offset", wide_center - player.global_position, ESTABLISHING_PULL_BACK_DURATION)
	pull_back.chain().tween_interval(ESTABLISHING_HOLD_DURATION)
	get_tree().create_timer(ESTABLISHING_PULL_BACK_DURATION * 0.5).timeout.connect(
		title_card.play.bind(ESTABLISHING_HOLD_DURATION + 0.6))
	await pull_back.finished

	# Back to the pilot, the HUD slides in and the player takes over
	var back = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	back.tween_property(camera, "zoom", initial_zoom, ESTABLISHING_RETURN_DURATION)
	back.tween_property(camera, "focus_offset", Vector2.ZERO, ESTABLISHING_RETURN_DURATION)
	for ui in gameplay_ui:
		back.tween_property(ui, "modulate:a", 1.0, 0.6).set_delay(ESTABLISHING_RETURN_DURATION * 0.6)
	await back.finished
	player.controls_enabled = true

## Hides the pilot where it will come out of the wormhole, before the sector shows up
func _prepare_arrival():
	var player: Player = world.player
	player.controls_enabled = false
	player.freeze = true
	player.linear_velocity = Vector2.ZERO
	var heading = (world.wormhole.global_position - player.global_position).normalized()
	player.rotation = heading.angle()
	player.sprites.scale = Vector2.ZERO
	player.get_node("PlayerHUD").visible = false
	player.get_node("Shield").modulate.a = 0.0

## A small wormhole opens behind the pilot's starting spot, the pilot shoots out of it
## and it closes. The player gets control back once out.
func _play_arrival():
	var player: Player = world.player
	var heading = Vector2.from_angle(player.rotation)
	var destination = player.global_position
	var origin = destination - heading * ARRIVAL_DISTANCE
	player.global_position = origin

	var portal = ARRIVAL_PORTAL_SCENE.instantiate()
	portal.monitoring = false
	portal.monitorable = false
	portal.scale = Vector2.ZERO
	portal.modulate.a = 0.0
	world.add_child(portal)
	portal.global_position = origin

	var opening = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	opening.tween_property(portal, "scale", Vector2.ONE * ARRIVAL_PORTAL_SCALE, ARRIVAL_OPEN_DURATION)
	opening.tween_property(portal, "modulate:a", 1.0, ARRIVAL_OPEN_DURATION * 0.5)
	await opening.finished

	player.sprites.scale = ARRIVAL_STREAK_STRETCH
	player.sprites.modulate = Color.WHITE * ARRIVAL_GLOW
	var emerging = create_tween().set_parallel()
	emerging.tween_property(player, "global_position", destination, ARRIVAL_EMERGE_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	emerging.tween_property(player.sprites, "scale", Vector2.ONE, ARRIVAL_STREAK_DURATION) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	emerging.tween_property(player.sprites, "modulate", Color.WHITE, ARRIVAL_GLOW_DURATION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	# The wormhole starts closing as soon as the pilot is out
	var closing = portal.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	closing.tween_interval(ARRIVAL_EMERGE_DURATION * 0.3)
	closing.chain().tween_property(portal, "scale", Vector2.ZERO, ARRIVAL_CLOSE_DURATION)
	closing.tween_property(portal, "modulate:a", 0.0, ARRIVAL_CLOSE_DURATION)
	closing.chain().tween_callback(portal.queue_free)
	await emerging.finished

	# The pilot keeps a bit of momentum
	player.freeze = false
	player.linear_velocity = heading * ARRIVAL_EXIT_SPEED
	player.get_node("PlayerHUD").visible = true
	create_tween().tween_property(player.get_node("Shield"), "modulate:a", 1.0, 0.4)
	# Brakes while the controls are off
	await get_tree().create_timer(ARRIVAL_STABILIZE_DURATION, false).timeout
	player.controls_enabled = true

## The fleet, plus the asteroids, enemies and wormhole close enough to it
func _establishing_shot_rect() -> Rect2:
	var center = world.mother_ship.global_position
	var rect = Rect2(world.player.global_position, Vector2.ZERO)
	for ship in get_tree().get_nodes_in_group("flock"):
		rect = rect.expand(ship.global_position)

	var surroundings = world.get_node("Asteroids").get_children() + world.get_node("Enemies").get_children()
	for node in surroundings:
		if node.global_position.distance_to(center) < ESTABLISHING_RANGE:
			rect = rect.expand(node.global_position)

	var wormhole = world.wormhole
	if wormhole.global_position.distance_to(center) < ESTABLISHING_RANGE:
		var radius = wormhole.get_collision_size() * wormhole.scale.x
		rect = rect.merge(Rect2(wormhole.global_position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
	return rect

func _on_convoy_reached_wormhole():
	call_deferred("_level_change")
	print('level ended')

func _on_player_reached_wormhole():
	print('you reached the level end')

func _level_change():
	current_world += 1
	
	if current_world == worlds.size():
		_show_end()
		return
	get_tree().paused = true

	var civilians_left = _count_civilians()
	await level_change.cover(current_world, civilians_left, _civilians_at_sector_start - civilians_left)
	_civilians_at_sector_start = civilians_left

	# Create a new world
	var new_world_scene = worlds[current_world]
	var new_world = new_world_scene.instantiate()
	
	# Get the new mothership position to compute the offset with ours
	# then move every ship in the fleet back by the offset, so that
	# we start over at the proper position
	world.restore_jumped_ships()
	var current_flock = world.get_node("Flock")
	var current_mothership = current_flock.get_node("MotherShip")
	var new_empty_flock = new_world.get_node("Flock")
	var new_mothership = new_empty_flock.get_node("MotherShip")
	var offset = current_mothership.global_position - new_mothership.global_position
	for child in current_flock.get_children():
		child.translate(-offset)
	
	var current_player = world.get_node("Player")
	var new_player = new_world.get_node("Player")
	var new_player_position = new_player.global_position
	current_player.global_position = new_player_position

	# Remove the new empty flock
	# then move the current flock to the new world to replace it
	new_world.remove_child(new_empty_flock)
	new_world.remove_child(new_player)
	
	# Delete the old world, add the new one after seeing the between-sectors screen
	world.remove_child(current_flock)
	world.remove_child(current_player)
	world.free()
	new_world.add_child(current_flock)
	new_world.add_child(current_player)
	self.add_child(new_world)
	world = new_world
	_prepare_arrival()

	await level_change.reveal()

	get_tree().paused = false
	await _play_arrival()

	sector_info.set_sector_number(current_world + 1)
	sector_info.show_sector_objectives(new_world)
	new_world.start_sector()

func _input(event):
	if InputMode.is_controller():
		if event is InputEventMouseMotion or event is InputEventKey:
			InputMode.use_mouse()
	if InputMode.is_mouse():
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			InputMode.use_controller()
	
	if OS.is_debug_build() and event.is_action_pressed("debug1"):
		_level_change()
	
	if OS.is_debug_build() and event.is_action_pressed("debug_fast_forward"):
		Engine.time_scale = 2.0 if Engine.time_scale == 1.0 else 1.0

func _on_dead_civilian(dead_ship: Node2D):
	if dead_ship is Player:
		Events.game_over.emit(GameOver.Reasons.PLAYER_DIED)
		return
	
	if dead_ship is MotherShip:
		Events.game_over.emit(GameOver.Reasons.MOTHERSHIP_DIED)
		return
	
	if dead_ship.is_in_group("flock") and dead_ship is AbstractCivilianShip:
		# The civilian is freed AFTER the signal is sent. So, it won't be counted as dead when we receive the signal.
		var nb_of_civilians_left = _count_civilians() - dead_ship.number_of_passengers
		_update_text(nb_of_civilians_left)
		if nb_of_civilians_left == 0:
			# This case should never happen here because if the fleet died then the mothership had to die first
			Events.game_over.emit(GameOver.Reasons.MOTHERSHIP_DIED)

func _count_civilians():
	var number_of_civilians = 0
	# Ships that already went through the wormhole are still part of the fleet
	for ship in get_tree().get_nodes_in_group("flock") + get_tree().get_nodes_in_group("jumped"):
		if ship is AbstractCivilianShip:
			number_of_civilians += ship.number_of_passengers
	return number_of_civilians

func _update_text(nb_of_civilians_left: int):
	civilians_left.update_text(nb_of_civilians_left)

func _on_game_over(reason: GameOver.Reasons):
	game_over.set_reason(reason)
	Engine.time_scale = 0.2
	
	var dramatic_zoom_target
	if reason == GameOver.Reasons.PLAYER_DIED:
		dramatic_zoom_target = WorldReference.current_world.player
	if reason == GameOver.Reasons.MOTHERSHIP_DIED:
		dramatic_zoom_target = WorldReference.current_world.mother_ship

	WorldReference.current_world.camera.do_focus_animation(dramatic_zoom_target)

	get_tree().paused = true
	game_over.visible = true

func _show_end():
	get_tree().paused = true
	level_end.visible = true

func _on_restart():
	Engine.time_scale = 1.0
	get_tree().paused = false
	FlockResources.reset()
	get_tree().reload_current_scene()
