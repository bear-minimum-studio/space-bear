class_name ShipBench
extends Node

## Measures what each upgrade is worth, one at a time, in the same little fight: the real ships, bullets, lasers
## and shields, against the real enemies, that are only made indestructible. No pilot, no luck: with --fixed-fps 60,
## the same command always gives the same numbers. After other measures, they may differ by a bullet or two.
## Used by test/balance/ShipBench.tscn, which prints a table, and by test/unit/test_balance.gd, which checks it.
##
## - firepower: damage per second on an enemy that circles around the fleet, as in the game
## - protection: damage per second that the fleet does not take thanks to a shield or a healer

const BASE = preload("res://ships/enemies/base-enemy/BaseEnemy.tscn")
const HEAVY = preload("res://ships/enemies/enemy/Enemy.tscn")
const CIVILIAN = preload("res://ships/civilians/civilian-ship/CivilianShip.tscn")
const MOTHER_SHIP = preload("res://ships/mother-ship/MotherShip.tscn")

## The attacks, from a patrol to the worst waves of the campaign
const WAVES = {
	"patrol": [BASE, BASE],
	"wave": [BASE, BASE, BASE, HEAVY],
	"assault": [BASE, BASE, BASE, BASE, HEAVY, HEAVY, HEAVY],
}
const INDESTRUCTIBLE = 1000000
const FAR_AWAY = 100000.0
const CELL = 74.0
const WARM_UP = 3.0
const DURATION = 30.0

var _world: AbstractWorld
var _fleet: Node2D
var _enemies: Node2D

## Ore to get there, from the plain ship: [element, total ore]
static func all_upgrades() -> Array:
	var all = []
	for first in ShipCatalog.catalog.ships + ShipCatalog.catalog.transport_upgrades + ShipCatalog.catalog.mother_ship_upgrades:
		_collect(first, 0, all)
	return all

static func _collect(element: ShipCatalogResourceElement, ore: int, all: Array):
	all.append([element, ore + element.price])
	for upgrade in element.upgrades:
		_collect(upgrade, ore + element.price, all)

## Damage per second on a single enemy
func firepower(element: ShipCatalogResourceElement, sector_seed := 1) -> float:
	await _set_up(sector_seed)
	_add_upgraded(element)
	var enemy = _add_enemy(BASE, Vector2(0, -340))
	# It flies as usual, without shooting
	for turret in enemy.get_node("Turrets").get_children():
		turret.free()
	await _wait(WARM_UP)
	var before = _health(enemy)
	await _wait(DURATION)
	var damage = before - _health(enemy)
	_clean_up()
	return damage / DURATION

## What a shield or a healer does against a wave: [damage per second avoided, part of the damage avoided]
func protection(element: ShipCatalogResourceElement, wave: Array, sector_seed := 1) -> Array[float]:
	var without = await damage_taken(element, wave, false, sector_seed)
	var with = await damage_taken(element, wave, true, sector_seed)
	return [without - with, 1.0 - with / without]

## Damage per second taken by the hulls of the ship and of the civilians around it.
## Unequipped, the ship is there all the same, for the enemies to shoot at.
func damage_taken(element: ShipCatalogResourceElement, wave: Array, equipped := true, sector_seed := 1) -> float:
	await _set_up(sector_seed)
	var center = _add_upgraded(element)
	if not equipped:
		for part in center.find_children("*", "Area2D", true, false):
			part.free()
	for x in range(-2, 3):
		for y in range(-2, 3):
			if maxi(absi(x), absi(y)) == 2:
				_add_ally(CIVILIAN).position = Vector2(x, y) * CELL
	for i in wave.size():
		_add_enemy(wave[i], Vector2.from_angle(TAU * i / wave.size()) * 600.0)
	await _wait(WARM_UP)
	var before = _fleet_health()
	await _wait(DURATION)
	var damage = before - _fleet_health()
	_clean_up()
	return damage / DURATION

func _fleet_health() -> int:
	return _fleet.get_children().reduce(func(sum, ship): return sum + _health(ship), 0)

func _health(ship: Node) -> int:
	return ship.get_node("HealthSystem").health

func _set_up(sector_seed: int):
	# What came before is gone, and the frames are regular
	await _wait(0.2)
	seed(sector_seed)
	# An empty sector, for the bullets. Its own mothership and pilot are too far away to matter.
	_world = load("res://world/AbstractWorld.tscn").instantiate()
	for node in ["Flock/MotherShip", "Player", "Wormhole"]:
		_world.get_node(node).position = Vector2(FAR_AWAY, FAR_AWAY)
	add_child(_world)
	_world.mother_ship.process_mode = Node.PROCESS_MODE_DISABLED
	_world.player.process_mode = Node.PROCESS_MODE_DISABLED
	_fleet = Node2D.new()
	add_child(_fleet)
	_enemies = Node2D.new()
	add_child(_enemies)

func _clean_up():
	_fleet.free()
	_enemies.free()
	_world.free()
	WorldReference.current_world = null

## The upgraded ship, or the mothership with that module, in the middle of the fight
func _add_upgraded(element: ShipCatalogResourceElement) -> Node2D:
	var node = element.scene.instantiate()
	if node is AbstractCivilianShip:
		node.free()
		return _add_ally(element.scene)
	node.free()
	var mother_ship: MotherShip = _add_ally(MOTHER_SHIP)
	for turret in mother_ship.get_node("Turrets").get_children():
		turret.free()
	mother_ship.upgrade(element)
	return mother_ship

func _add_ally(scene: PackedScene) -> Node2D:
	var ship = scene.instantiate()
	_make_indestructible(ship)
	_fleet.add_child(ship)
	# It stays there
	ship.set_physics_process(false)
	return ship

func _add_enemy(scene: PackedScene, place: Vector2) -> Node2D:
	var enemy = scene.instantiate()
	enemy.position = place
	enemy.rotation = (-place).angle()
	_make_indestructible(enemy)
	_enemies.add_child(enemy)
	return enemy

func _make_indestructible(ship: Node):
	ship.get_node("HealthSystem").max_health = INDESTRUCTIBLE

func _wait(seconds: float):
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await get_tree().physics_frame

## It shoots at the enemies: neither a shield nor a healer
static func is_armed(element: ShipCatalogResourceElement) -> bool:
	var node = element.scene.instantiate()
	var turrets = node.get_node_or_null("Turrets")
	var armed = turrets != null and turrets.get_children().any(func(turret): return turret.turret_allegiance == AbstractTurret.Allegiance.ALLY)
	node.free()
	return armed
