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
## Where the fleet arrives after the last sector, before the end screen. Without it, the end screen comes right away.
@export var homecoming: PackedScene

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
## The civilians saved at the end can beat the record. Never when starting from a later sector.
@export var keep_record = true

## Generated sectors decided during the run, by index in worlds: they are played instead of its scenes
var planned_sectors: Dictionary[int, SectorPlan] = {}

var current_world = 0
## Lost or won: only an end screen is left
var is_run_over = false
## Since the start of the run. With the ones in the fleet, everyone the pilot could have saved.
var _civilians_lost = 0
## Never brought back to the fleet before it left their sector
var _civilians_left_behind = 0
## In the current sector, for the next warp screen
var _lost_in_sector = 0
var _rescued_in_sector = 0

func _ready():
	Engine.time_scale = 1.0
	current_world = first_world
	if starting_ore > 0:
		FlockResources.earn_resources(starting_ore)

	# Create a new world
	var new_world = _new_world(current_world)
	_add_start_fleet(new_world)
	self.add_child(new_world)
	world = new_world
	
	Events.dead_ship.connect(_on_dead_civilian)
	Events.game_over.connect(_on_game_over)
	Events.restart.connect(_on_restart)
	_update_count(_count_civilians())
	
	Events.convoy_reached_wormhole.connect(_on_convoy_reached_wormhole)
	Events.ship_rescued.connect(_on_ship_rescued)

	_show_sector_in_hud()
	if Prologue.consume_pending_warp():
		await arrival.play_from_prologue(world)
	else:
		arrival.prepare(world)
		await arrival.play(_sector_name())
	_start_sector()
	Events.game_ready.emit()

func _new_world(index: int) -> AbstractWorld:
	if planned_sectors.has(index):
		return GeneratedWorld.from_plan(planned_sectors[index])
	return worlds[index].instantiate()

func _sector_name() -> String:
	return world.title if world.title != "" else "Sector %d" % (current_world + 1)

func _show_sector_in_hud():
	sector_label.text = _sector_name()
	# Progress toward the wormhole only matters when there is one to reach
	fleet_progression.visible = world.has_wormhole_ahead()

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
	if world is Homecoming:
		_show_end()
		return
	_civilians_left_behind += _count_left_behind()
	current_world += 1
	
	var is_over = current_world >= worlds.size()
	if is_over and homecoming == null:
		_show_end()
		return
	get_tree().paused = true

	await level_change.cover(current_world, _count_civilians(), _lost_in_sector, _rescued_in_sector,
		"your new home" if is_over else "")
	_lost_in_sector = 0
	_rescued_in_sector = 0

	# Create a new world
	var new_world = homecoming.instantiate() if is_over else _new_world(current_world)
	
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

	if is_over:
		arrival.hide_gameplay_ui()
	await arrival.reveal(_sector_name())
	_start_sector()
	if is_over:
		_play_homecoming()

## The fleet flies to its planet among the others, the pilot too, until the mothership is there
func _play_homecoming():
	await arrival.show_homecoming(world)
	if not world.has_arrived:
		await world.arrived
	await arrival.leave_homecoming(world)
	if not is_run_over:
		_show_end()

func _input(event):
	if OS.is_debug_build() and event.is_action_pressed("debug1"):
		keep_record = false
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
	
	if dead_ship is AbstractCivilianShip:
		_civilians_lost += dead_ship.number_of_passengers
		_lost_in_sector += dead_ship.number_of_passengers
		# The civilian is freed AFTER the signal is sent. So, it won't be counted as dead when we receive the signal.
		# Losing them all is not a game over: the mothership can still make it, for the saddest ending
		_update_count(_count_civilians(dead_ship))

func _on_ship_rescued(ship: AbstractCivilianShip):
	_rescued_in_sector += ship.number_of_passengers
	Effects.show_civilian_rescue(ship.global_position, ship.number_of_passengers)
	_update_count(_count_civilians())

## Civilians in the fleet, without the ones of the ship that is dying
func _count_civilians(dying_ship: Node2D = null) -> int:
	var number_of_civilians = 0
	# Ships that already went through the wormhole are still part of the fleet
	for ship in get_tree().get_nodes_in_group(Groups.FLOCK) + get_tree().get_nodes_in_group(Groups.JUMPED):
		# Several ships can die in the same frame: the first ones are still in the group
		if ship is AbstractCivilianShip and ship != dying_ship and not ship.is_queued_for_deletion():
			number_of_civilians += ship.number_of_passengers
	return number_of_civilians

## Civilians still out there in the sector, not part of the fleet
func _count_left_behind() -> int:
	return world.find_children("*", "Node2D", true, false) \
		.filter(func(node): return node is AbstractCivilianShip and not node.is_queued_for_deletion() \
			and not node.is_in_group(Groups.FLOCK) and not node.is_in_group(Groups.JUMPED)) \
		.reduce(func(total, ship): return total + ship.number_of_passengers, 0)

func _update_count(nb_of_civilians_left: int):
	civilians_left.update_count(nb_of_civilians_left)

func _on_game_over(reason: GameOver.Reasons):
	Engine.time_scale = 0.2
	
	var dramatic_zoom_target
	if reason == GameOver.Reasons.PLAYER_DIED:
		dramatic_zoom_target = WorldReference.current_world.player
	if reason == GameOver.Reasons.MOTHERSHIP_DIED:
		dramatic_zoom_target = WorldReference.current_world.mother_ship

	WorldReference.current_world.camera.do_focus_animation(dramatic_zoom_target)

	_end_run()
	game_over.show_defeat(reason, current_world + 1, _count_civilians())

func _show_end():
	_end_run()
	var saved = _count_civilians()
	level_end.show_result(saved, _civilians_lost, _civilians_left_behind, CiviliansRecord.best())
	if keep_record and first_world == 0:
		CiviliansRecord.submit(saved)

## An end screen is up, and the player had the time to read it
func can_restart() -> bool:
	return game_over.can_restart() or level_end.can_restart()

## No pause menu over the end screens: resuming would unpause a run that is over
func _end_run():
	is_run_over = true
	pause_menu.process_mode = Node.PROCESS_MODE_DISABLED
	pause_menu.visible = false
	# The HUD, the radio, the indicators: everything under the end screens
	for node in $CanvasLayer.get_children():
		if node is CanvasItem and node.get_index() < game_over.get_index():
			node.visible = false
	get_tree().paused = true

func _on_restart():
	Engine.time_scale = 1.0
	get_tree().paused = false
	FlockResources.reset()
	get_tree().reload_current_scene()
