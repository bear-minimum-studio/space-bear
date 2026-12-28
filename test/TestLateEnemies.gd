extends Node

## Test scene for the enemies of the last sectors and for the missiles, in the real game. Keys:
## 1 = a wave with a shield, 2 = with a healer, 3 = with missiles, 4 = all of them.
## 5 = the turret ships of the fleet get missiles, for free. R = start over.
## With "-- 5 4" on the command line, these keys are pressed on their own.

const M = ShipCatalog.ShipModels
const BASE = preload("res://ships/enemies/base-enemy/BaseEnemy.tscn")
const SHIELD = preload("res://ships/enemies/shield-enemy/ShieldEnemy.tscn")
const HEALING = preload("res://ships/enemies/healing-enemy/HealingEnemy.tscn")
const MISSILE = preload("res://ships/enemies/missile-enemy/MissileEnemy.tscn")
const WAVES: Dictionary[Key, Array] = {
	KEY_1: [BASE, SHIELD, BASE],
	KEY_2: [BASE, HEALING, BASE],
	KEY_3: [MISSILE, MISSILE],
	KEY_4: [BASE, SHIELD, MISSILE, HEALING, BASE],
}

@onready var game = $Game

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Straight to the fight
	Dialogue.enabled = false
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
	if key == KEY_5:
		_give_missiles()
	elif key in WAVES:
		var event = SectorEvent.new()
		event.direction = SectorEvent.Direction.AHEAD
		event.distance = 1000.0
		event.enemies.assign(WAVES[key])
		game.world.event_spawner.trigger(event)

## The turret ships get a launcher, the ones that already have it get the second one
func _give_missiles():
	for ship in game.world.civilians():
		for upgrade in ShipCatalog.upgrades_of(ship):
			if upgrade.ship_model in [M.MISSILE, M.MISSILE_2]:
				ship.upgrade(upgrade)
