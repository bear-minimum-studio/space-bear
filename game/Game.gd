extends Node2D

var world: AbstractWorld
@onready var civilians_left = $CanvasLayer/HUD/BottomLeft/VBox/Counters/CiviliansLeft
@onready var game_over = $CanvasLayer/GameOver
@onready var level_end = $CanvasLayer/LevelEnd
@onready var pause_menu = $CanvasLayer/PauseMenu
@onready var level_change = $CanvasLayer/LevelChange
@onready var sector_info = $CanvasLayer/HUD/TopMiddle/SectorInfo
@onready var sector_label = $CanvasLayer/HUD/TopLeft/VBox/SectorLabel
@onready var fleet_progression = $CanvasLayer/HUD/TopRight/FleetProgression
## The pilot flying into each sector, before the player takes over
@onready var arrival: SectorArrival = $Arrival

@export var worlds : Array[PackedScene] = []

## To start straight into a later sector with a ready-made fleet (see the presets in test/sectors/)
@export_group("Testing")
## Index in worlds of the sector to start from
@export var first_world = 0
## Ore the fleet has at the start
@export var starting_ore = 0
## Ships that join the mothership in the first sector. They line up behind it in the same
## formation as in every sector, from front to back in their order here, their roles deciding the places
## in a row: their positions in the scene don't matter.
@export var start_fleet: Node2D

var current_world = 0
var _civilians_at_sector_start = 0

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

	_show_sector_in_hud()
	if Prologue.consume_pending_warp():
		await arrival.play_from_prologue(world)
	else:
		arrival.prepare(world)
		await arrival.play(current_world + 1)
	_start_sector()
	Events.game_ready.emit()

func _show_sector_in_hud():
	sector_label.text = "Sector %d" % (current_world + 1)
	# Progress toward the wormhole only matters when there is one to reach
	fleet_progression.visible = not world.rift_appears_on_objectives

## The pilot has arrived, the player has control
func _start_sector():
	# The commander's intro comes before the objectives' messages
	world.start_sector()
	sector_info.show_sector_objectives(world)

## Moves the ships of start_fleet into the world's fleet, lined up behind the mothership, before it starts
func _add_start_fleet(new_world: Node2D):
	if start_fleet == null:
		return
	var flock = new_world.get_node("Flock")
	for ship in start_fleet.get_children():
		start_fleet.remove_child(ship)
		flock.add_child(ship)
	new_world.line_up_fleet()
	start_fleet.queue_free()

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
	
	# The fleet and the pilot go to the new sector, where they replace the ones of its scene
	world.restore_jumped_ships()
	var current_flock = world.get_node("Flock")
	var current_player = world.get_node("Player")
	var new_player = new_world.get_node("Player")
	current_player.position = new_player.position
	new_world.remove_child(new_player)
	new_player.queue_free()

	# Delete the old world, add the new one after seeing the between-sectors screen
	world.remove_child(current_flock)
	world.remove_child(current_player)
	world.free()
	new_world.welcome_fleet(current_flock)
	new_world.add_child(current_player)
	self.add_child(new_world)
	world = new_world
	arrival.prepare(world)
	_show_sector_in_hud()

	await arrival.reveal(current_world + 1)
	_start_sector()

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
	
	if dead_ship.is_in_group(Groups.FLOCK) and dead_ship is AbstractCivilianShip:
		# The civilian is freed AFTER the signal is sent. So, it won't be counted as dead when we receive the signal.
		var nb_of_civilians_left = _count_civilians() - dead_ship.number_of_passengers
		_update_text(nb_of_civilians_left)
		if nb_of_civilians_left == 0:
			# This case should never happen here because if the fleet died then the mothership had to die first
			Events.game_over.emit(GameOver.Reasons.MOTHERSHIP_DIED)

func _count_civilians():
	var number_of_civilians = 0
	# Ships that already went through the wormhole are still part of the fleet
	for ship in get_tree().get_nodes_in_group(Groups.FLOCK) + get_tree().get_nodes_in_group(Groups.JUMPED):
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
