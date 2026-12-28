extends Node

## Test scene for the upgrades of the mothership, in the real game. Keys, for free:
## 1 = shield, 2 = guns: the next level of it, up to the third one.
## 3 = the ships of the fleet that can be upgraded go up one level, a random one.
## 4 = a wave from ahead, 5 = damages the hull of every ship of the fleet, R = start over.
## With "-- 1 1 4" on the command line, these keys are pressed on their own.

const M = ShipCatalog.ShipModels
const WAVE = [preload("res://ships/enemies/enemy/Enemy.tscn"), preload("res://ships/enemies/base-enemy/BaseEnemy.tscn")]
const WAVE_SIZE = 4
const HULL_DAMAGE = 0.5

@onready var game = $Game

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	await Events.game_ready
	for arg in OS.get_cmdline_user_args():
		_do(OS.find_keycode_from_string(arg))

func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		_do(event.keycode)

func _do(key: Key):
	if key == KEY_R:
		Events.restart.emit()
		return
	if game.is_run_over or game.world == null or not game.world.started:
		return
	match key:
		KEY_1: _upgrade([M.RAMPART, M.RAMPART_2, M.RAMPART_3])
		KEY_2: _upgrade([M.ARTILLERY, M.ARTILLERY_2, M.ARTILLERY_3])
		KEY_3: _upgrade_fleet()
		KEY_4: _send_wave()
		KEY_5: _damage_fleet()

func _upgrade(branch: Array):
	var mother_ship: MotherShip = game.world.mother_ship
	for element in ShipCatalog.upgrades_of(mother_ship):
		if element.ship_model in branch:
			mother_ship.upgrade(element)

func _upgrade_fleet():
	for ship in game.world.civilians():
		if ShipCatalog.is_upgradable(ship) and not ship.is_queued_for_deletion():
			ship.upgrade(ShipCatalog.upgrades_of(ship).pick_random())

func _send_wave():
	var event = SectorEvent.new()
	event.direction = SectorEvent.Direction.AHEAD
	for i in WAVE_SIZE:
		event.enemies.append(WAVE[i % WAVE.size()])
	game.world.event_spawner.trigger(event)

func _damage_fleet():
	for ship in [game.world.mother_ship] + game.world.civilians():
		var health: HealthSystem = ship.get_node("HealthSystem")
		health.on_hit(floori(health.health * HULL_DAMAGE))
