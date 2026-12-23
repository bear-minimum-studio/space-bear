extends Node2D

var world: AbstractWorld
@onready var civilians_left = $CanvasLayer/HUD/BottomLeft/VBox/Counters/CiviliansLeft
@onready var game_over = $CanvasLayer/GameOver
@onready var level_end = $CanvasLayer/LevelEnd
@onready var pause_menu = $CanvasLayer/PauseMenu
@onready var level_change = $CanvasLayer/LevelChange
@onready var route_choice: RouteChoice = $CanvasLayer/RouteChoice
@onready var fuel_hud = $CanvasLayer/HUD/BottomLeft/VBox/Counters/FuelHUD
@onready var sector_info = $CanvasLayer/HUD/TopMiddle/SectorInfo
@onready var sector_label = $CanvasLayer/HUD/TopLeft/VBox/SectorLabel
@onready var fleet_progression = $CanvasLayer/HUD/TopRight/FleetProgression
## The pilot flying into each sector, before the player takes over
@onready var arrival: SectorArrival = $Arrival

@export var worlds : Array[PackedScene] = []
## What the jumps cost, and the detours. Several routes to a sector: the player picks one.
## None: the jump is free. The first one to a sector plays the one of worlds.
@export var routes: Array[SectorRoute] = []
## Ships left behind for each unit of fuel missing for a jump, from the tail of the convoy
@export_range(0, 5) var ships_per_missing_fuel = 1

## To start straight into a later sector with a ready-made fleet (see the presets in test/sectors/)
@export_group("Testing")
## Index in worlds of the sector to start from
@export var first_world = 0
## Ore the fleet has at the start
@export var starting_ore = 0
## Fuel the fleet has at the start. -1: the same as a new game
@export var starting_fuel = -1
## Ships that join the mothership in the first sector. They line up behind it in the same
## formation as in every sector, from front to back in their order here, their roles deciding the places
## in a row: their positions in the scene don't matter.
@export var start_fleet: Node2D
## The civilians saved at the end can beat the record. Never when starting from a later sector.
@export var keep_record = true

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
	if starting_fuel >= 0:
		FlockResources.set_fuel(starting_fuel)

	# Create a new world
	var new_world_scene = worlds[current_world]
	var new_world = new_world_scene.instantiate()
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
		await arrival.play(current_world + 1)
	_start_sector()
	Events.game_ready.emit()

func _show_sector_in_hud():
	sector_label.text = "Sector %d" % (current_world + 1)
	# Progress toward the wormhole only matters when there is one to reach
	fleet_progression.visible = not world.rift_appears_on_objectives
	fuel_hud.needed = _cheapest_jump(current_world + 1)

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
	_civilians_left_behind += _count_left_behind()
	current_world += 1
	
	if current_world == worlds.size():
		_show_end()
		return
	get_tree().paused = true

	await level_change.cover(current_world, _count_civilians(), _lost_in_sector, _rescued_in_sector)
	_lost_in_sector = 0
	_rescued_in_sector = 0

	# Create a new world
	var route = await _pick_route()
	_burn_fuel(route)
	var new_world_scene = worlds[current_world] if route == null or route.world == null else route.world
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

func _routes_to(index: int) -> Array[SectorRoute]:
	return routes.filter(func(route): return route.to_world == index)

func _cheapest_jump(index: int) -> int:
	var costs = _routes_to(index).map(func(route): return route.fuel_cost)
	return 0 if costs.is_empty() else costs.min()

## The way to the sector to come: the player's choice if there are several, null if the jump is free
func _pick_route() -> SectorRoute:
	var choices = _routes_to(current_world)
	if choices.size() < 2:
		return null if choices.is_empty() else choices[0]
	var needed_later = 0
	for index in range(current_world + 1, worlds.size()):
		needed_later += _cheapest_jump(index)
	return await route_choice.choose(choices, FlockResources.fuel, needed_later,
		func(route): return _ships_without_fuel(route).size())

## The ships the jump would leave behind: the last ones of the convoy
func _ships_without_fuel(route: SectorRoute) -> Array:
	var missing = maxi(route.fuel_cost - FlockResources.fuel, 0)
	var ships = (get_tree().get_nodes_in_group(Groups.FLOCK) + get_tree().get_nodes_in_group(Groups.JUMPED)).filter(
		func(ship): return ship is AbstractCivilianShip and not ship is MotherShip and not ship.is_queued_for_deletion())
	ships.sort_custom(func(a, b): return a.formation_rank > b.formation_rank)
	return ships.slice(0, missing * ships_per_missing_fuel)

## Pays for the jump. Never stuck: short of fuel, the fleet leaves without its last ships.
func _burn_fuel(route: SectorRoute):
	if route == null:
		return
	var abandoned = _ships_without_fuel(route)
	FlockResources.set_fuel(FlockResources.fuel - route.fuel_cost)
	if abandoned.is_empty():
		return
	var passengers = 0
	for ship in abandoned:
		passengers += ship.number_of_passengers
		ship.free()
	_civilians_left_behind += passengers
	_update_count(_count_civilians())
	level_change.add_left_behind(_count_civilians(), abandoned.size(), passengers)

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
