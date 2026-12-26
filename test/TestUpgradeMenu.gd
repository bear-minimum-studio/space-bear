extends Node

## Test scene for the upgrade menu, in the real game, with plenty of ore. Keys, each one opens the menu on a ship:
## 1 = a civilian ship, 2 = a turret ship, 3 = a transport: the hull changes with the upgrade.
## 4 = a cruiser, 5 = a giant shield ship: only turrets or a larger shield are added.
## 6 = a civilian ship without enough ore for everything. 7 = the mothership, which gets modules. R = start over.
## Then as in the game: arrows, stick or mouse to choose, space, A or click to upgrade, escape or B to leave.
## With "-- 3 Down" on the command line, these keys are pressed on their own. "Controller" and "Touch" change
## the device in use.

const M = ShipCatalog.ShipModels
const NOT_MUCH = 10
## Before the keys of the command line: the time for the title of the sector to go
const START_DELAY = 5.0

@onready var game = $Game

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	await Events.game_ready
	if not OS.get_cmdline_user_args().is_empty():
		await get_tree().create_timer(START_DELAY).timeout
	for arg in OS.get_cmdline_user_args():
		await get_tree().create_timer(0.5).timeout
		match arg:
			"Controller": InputMode.use_controller()
			"Touch": InputMode.use_touch()
			_: _press(OS.find_keycode_from_string(arg))

func _press(key: Key):
	for pressed in [true, false]:
		# Before the nodes process the frame, like a real key
		await get_tree().process_frame
		var event = InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		# As the device in use: a key goes back to the mouse and keyboard
		var source = InputMode.source
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		InputMode.source = source

func _unhandled_input(event):
	if not event is InputEventKey or not event.pressed or event.echo or get_tree().paused:
		return
	match event.keycode:
		KEY_1: _open_on(M.CIVILIAN)
		KEY_2: _open_on(M.SMALL_TURRET)
		KEY_3: _open_on(M.TRANSPORT)
		KEY_4: _open_on(M.CRUISER)
		KEY_5: _open_on(M.SHIELD)
		KEY_6:
			FlockResources.resources = NOT_MUCH
			FlockResources.resources_change.emit()
			_open_on(M.CIVILIAN)
		KEY_7: _open_menu(game.world.mother_ship)
		KEY_R: Events.restart.emit()

func _open_on(model: ShipCatalog.ShipModels):
	if game.is_run_over or game.world == null:
		return
	var ship = _find(model)
	if ship == null:
		# Made from a transport
		_find(M.TRANSPORT).upgrade(Helpers.find_in_array(ShipCatalog.catalog.transport_upgrades,
			func(upgrade): return upgrade.ship_model == model))
		ship = _find(model)
	_open_menu(ship)

func _open_menu(ship: AbstractCivilianShip):
	ship.select()
	Events.selected_ship_changed.emit(ship)
	var event = InputEventAction.new()
	event.action = "upgrade"
	event.pressed = true
	Input.parse_input_event(event)

func _find(model: ShipCatalog.ShipModels) -> AbstractCivilianShip:
	return Helpers.find_in_array(game.world.civilians(),
		func(ship): return ship.ship_model == model and not ship.is_queued_for_deletion())
