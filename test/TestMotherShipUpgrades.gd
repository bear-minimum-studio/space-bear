extends Node

## Test scene for the upgrades of the mothership, in the real game. Keys, for free:
## 1 = shield, 2 = guns, 3 = repair bay: the first level, then the second one. The first choice closes the others.
## 4 = a wave from ahead, 5 = damages the hull of every ship of the fleet, R = start over.
## With "-- 1 1 4" on the command line, these keys are pressed on their own.

const WAVE = [preload("res://ships/enemies/Enemy.tscn"), preload("res://ships/enemies/BaseEnemy.tscn")]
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
		KEY_1: _upgrade(ShipCatalog.ShipModels.RAMPART)
		KEY_2: _upgrade(ShipCatalog.ShipModels.ARTILLERY)
		KEY_3: _upgrade(ShipCatalog.ShipModels.WORKSHOP)
		KEY_4: _send_wave()
		KEY_5: _damage_fleet()

func _upgrade(branch: ShipCatalog.ShipModels):
	var mother_ship: MotherShip = game.world.mother_ship
	for element in ShipCatalog.upgrades_of(mother_ship):
		# The second level comes right after the first one in ShipModels
		if element.ship_model in [branch, branch + 1]:
			mother_ship.upgrade(element)
			return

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
