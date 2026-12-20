extends Node2D

@onready var world: Node2D
@onready var civilians_left = $CanvasLayer/HUD/BottomLeft/VBox/Counters/CiviliansLeft
@onready var game_over = $CanvasLayer/GameOver
@onready var level_end = $CanvasLayer/LevelEnd
@onready var pause_menu = $CanvasLayer/PauseMenu
@onready var level_change = $CanvasLayer/LevelChange
@onready var sector_info = $CanvasLayer/HUD/TopMiddle/SectorInfo
@onready var title_card = $CanvasLayer/TitleCard
@onready var sector_title = $CanvasLayer/SectorTitle
@onready var sector_label = $CanvasLayer/HUD/TopLeft/VBox/SectorLabel
@onready var fleet_progression = $CanvasLayer/HUD/TopRight/FleetProgression
## Hidden during the establishing shot, so that it looks like a movie
@onready var gameplay_ui: Array[CanvasItem] = [
	$CanvasLayer/HUD,
	# The radar's arrows around the pilot
	$CanvasLayer/ObjectiveIndicator,
	$CanvasLayer/AttackedShipsIndicator,
	$CanvasLayer/AsteroidWarningIndicator,
	$CanvasLayer/EnemyWarningIndicator,
]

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

## At the start of every sector, the pilot drops out of light speed behind the fleet
## and streaks along it to its spot (see HyperspaceArrival).
## Speed left at the end, then the ship stabilizes before the player takes over
const ARRIVAL_EXIT_SPEED = 40.0
const ARRIVAL_STABILIZE_DURATION = 0.3
## The camera is zoomed out by that much during the flight, to show more of the fleet
const ARRIVAL_ZOOM_OUT = 0.7

@export var worlds : Array[PackedScene] = []

## To start straight into a later sector with a ready-made fleet (see the presets in test/sectors/)
@export_group("Testing")
## Index in worlds of the sector to start from
@export var first_world = 0
## Ore the fleet has at the start
@export var starting_ore = 0
## Ships that join the mothership in the first sector. They line up behind it in the same
## formation as after the regroup, in their order here: their positions in the scene don't matter.
@export var start_fleet: Node2D

var current_world = 0
var _civilians_at_sector_start = 0
## Where the pilot ends its flight, and the camera's zoom then
var _arrival_destination = Vector2.ZERO
var _arrival_zoom = Vector2.ONE

func _ready():
	Engine.time_scale = 1.0
	current_world = first_world
	if starting_ore > 0:
		FlockResources.earn_resources(starting_ore)

	# Create a new world
	var new_world_scene = worlds[current_world]
	var new_world = new_world_scene.instantiate()
	_add_start_fleet(new_world)
	self.add_child(new_world)
	world = new_world
	
	Events.dead_ship.connect(_on_dead_civilian)
	Events.game_over.connect(_on_game_over)
	Events.restart.connect(_on_restart)
	_civilians_at_sector_start = _count_civilians()
	_update_text(_civilians_at_sector_start)
	
	Events.convoy_reached_wormhole.connect(_on_convoy_reached_wormhole)
	Events.ship_rescued.connect(func(_ship): _update_text(_count_civilians()))

	sector_label.text = "Sector %d" % (current_world + 1)
	# Progress toward the wormhole only matters when there is one to reach
	fleet_progression.visible = not world.rift_appears_on_objectives
	if Prologue.consume_pending_warp():
		await _arrive_from_prologue()
	else:
		_prepare_arrival()
		await _play_arrival()
	# The commander's intro comes before the objectives' messages
	world.start_sector()
	sector_info.show_sector_objectives(world)
	Events.game_ready.emit()

## Moves the ships of start_fleet into the world's fleet, lined up behind the mothership, before it starts
func _add_start_fleet(new_world: Node2D):
	if start_fleet == null:
		return
	var flock = new_world.get_node("Flock")
	var mothership_position = flock.position + flock.get_node("MotherShip").position
	var heading = (new_world.get_node("Wormhole").position - mothership_position).normalized()
	var grid = FleetGrid.new(FleetRegroup.COLUMNS)
	for ship in start_fleet.get_children():
		var offset = FleetRegroup.formation_offset(grid.take(FleetRegroup.cells_for(ship)), heading)
		start_fleet.remove_child(ship)
		flock.add_child(ship)
		ship.position = mothership_position - flock.position + offset
		ship.rotation = heading.angle()
		ship.rotation_target = ship.rotation
	start_fleet.queue_free()

## The prologue ends on the warp screen: finish that warp into sector 1,
## the pilot comes out of a wormhole, then the camera pulls back to show
## the whole fleet and what lies ahead of it
func _arrive_from_prologue():
	get_tree().paused = true
	# Nothing played yet: no summary, only the warp
	await level_change.cover_with("", "", 0, "", Color.WHITE, true)

	# Behind the warp screen: close on the pilot, no HUD, no control
	var camera: Camera2D = world.camera
	var player: Node2D = world.player
	var initial_zoom = camera.zoom
	camera.zoom = initial_zoom * ESTABLISHING_CLOSE_ZOOM
	for ui in gameplay_ui:
		ui.modulate.a = 0.0
	_prepare_arrival()

	await _reveal_arrival(false)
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

## Puts the pilot at the start of its flight, behind the fleet, before the sector shows up
func _prepare_arrival():
	var player: Player = world.player
	player.controls_enabled = false
	player.freeze = true
	# Invulnerable while it went through the wormhole
	player.health_system.invulnerable = false
	player.linear_velocity = Vector2.ZERO
	# Flies through the fleet without bumping into it
	player.get_node("CollisionShape2D").set_deferred("disabled", true)
	var heading = (world.wormhole.global_position - player.global_position).normalized()
	player.rotation = heading.angle()
	player.get_node("Shield").modulate.a = 0.0

	var fleet = get_tree().get_nodes_in_group("flock")
	_arrival_destination = HyperspaceArrival.beside(player.global_position, heading, fleet)
	var origin = HyperspaceArrival.start_point(_arrival_destination, heading, fleet)
	HyperspaceArrival.prepare(player, player.sprites, origin)

	# The camera sticks to the pilot during the flight, zoomed out
	var camera: Camera2D = world.camera
	_arrival_zoom = camera.zoom
	camera.zoom = _arrival_zoom * ARRIVAL_ZOOM_OUT
	camera.position_smoothing_enabled = false
	camera.reset_smoothing()

## The warp screen jumps into the sector while the pilot's flight starts
func _reveal_arrival(with_summary := true):
	level_change.reveal(with_summary)
	await level_change.jumped
	get_tree().paused = false
	# Without a summary, it is the arrival from the prologue: the game's title has the screen
	await _play_arrival(with_summary)

## The pilot streaks along the fleet and brakes at its spot.
## The player gets control back once there.
## The sector's number is announced big meanwhile, unless announce_sector is false.
func _play_arrival(announce_sector := true):
	if announce_sector:
		sector_title.announce(current_world + 1)
	var player: Player = world.player
	var camera: Camera2D = world.camera
	create_tween().tween_property(camera, "zoom", _arrival_zoom, HyperspaceArrival.DURATION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await HyperspaceArrival.play(player, player.sprites, _arrival_destination, world)
	camera.position_smoothing_enabled = true
	player.get_node("CollisionShape2D").set_deferred("disabled", false)

	# The pilot keeps a bit of momentum
	player.freeze = false
	player.linear_velocity = Vector2.from_angle(player.rotation) * ARRIVAL_EXIT_SPEED
	create_tween().tween_property(player.get_node("Shield"), "modulate:a", 1.0, 0.4)
	# Brakes while the controls are off
	await get_tree().create_timer(ARRIVAL_STABILIZE_DURATION, false).timeout
	player.controls_enabled = true

## The fleet, plus the stranded ships, asteroids, enemies and wormhole close enough to it
func _establishing_shot_rect() -> Rect2:
	var center = world.mother_ship.global_position
	var rect = Rect2(world.player.global_position, Vector2.ZERO)
	for ship in get_tree().get_nodes_in_group("flock"):
		rect = rect.expand(ship.global_position)

	var surroundings = world.get_node("Asteroids").get_children() + world.get_node("Enemies").get_children() \
		+ get_tree().get_nodes_in_group(FleetRegroup.STRANDED_GROUP)
	for node in surroundings:
		if node.global_position.distance_to(center) < ESTABLISHING_RANGE:
			rect = rect.expand(node.global_position)

	var wormhole = world.wormhole
	if wormhole.visible and wormhole.global_position.distance_to(center) < ESTABLISHING_RANGE:
		var radius = wormhole.get_collision_size() * wormhole.scale.x
		rect = rect.merge(Rect2(wormhole.global_position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
	return rect

func _on_convoy_reached_wormhole():
	call_deferred("_level_change")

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

	# Remove the new empty flock and pilot
	# then move the current flock to the new world to replace them
	new_world.remove_child(new_empty_flock)
	new_world.remove_child(new_player)
	new_empty_flock.queue_free()
	new_player.queue_free()
	
	# Delete the old world, add the new one after seeing the between-sectors screen
	world.remove_child(current_flock)
	world.remove_child(current_player)
	world.free()
	new_world.add_child(current_flock)
	new_world.add_child(current_player)
	self.add_child(new_world)
	world = new_world
	_prepare_arrival()
	sector_label.text = "Sector %d" % (current_world + 1)
	# Progress toward the wormhole only matters when there is one to reach
	fleet_progression.visible = not world.rift_appears_on_objectives

	await _reveal_arrival()

	new_world.start_sector()
	sector_info.show_sector_objectives(new_world)

func _input(event):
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

	_end_run()
	game_over.visible = true

func _show_end():
	_end_run()
	level_end.visible = true

## No pause menu over the end screens: resuming would unpause a run that is over
func _end_run():
	pause_menu.process_mode = Node.PROCESS_MODE_DISABLED
	pause_menu.visible = false
	get_tree().paused = true

func _on_restart():
	Engine.time_scale = 1.0
	get_tree().paused = false
	FlockResources.reset()
	get_tree().reload_current_scene()
