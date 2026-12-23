extends Node
class_name FleetAlert

## Foresees the attacks: the fleet travels in a loose formation, and closes ranks before enemies reach it.
## It counts the enemies already there, with their speed, and the waves of the sector still to come.
## The fleet spreads out again once no attack is coming for a while (see AbstractWorld).

signal alert_changed(on_alert: bool)

## The alert is raised that many seconds before the attack: the ships need about 5 to close ranks
@export_range(0.0, 30.0, 0.5) var warning_time = 8.0
## Once on alert, an attack coming within that many seconds keeps it going:
## the ships would hardly have the time to spread out and come back
@export_range(0.0, 60.0, 1.0) var calm_time = 25.0
## Seconds without any such attack before the fleet spreads out again
@export_range(0.0, 30.0, 0.5) var calm_delay = 4.0
## An enemy this close to a ship is attacking it
@export_range(0.0, 1000.0, 10.0) var attack_distance = 400.0
## Said by the mothership, in a bubble above it, when the alert is raised
@export var announcement = "Enemies incoming! Battle formation!"
## Said the same way when the alert is over and the fleet spreads out again
@export var all_clear_announcement = "All clear! Back to cruise formation."

@onready var world: AbstractWorld = get_parent()

var on_alert = false
var _time_since_attack = 0.0

func _physics_process(delta):
	# Nobody is in formation anymore
	if world.evacuation.is_active:
		return
	if seconds_to_attack() < (calm_time if on_alert else warning_time):
		_time_since_attack = 0.0
		_set_alert(true)
	elif on_alert:
		_time_since_attack += delta
		if _time_since_attack >= calm_delay:
			_set_alert(false)

func _set_alert(value: bool):
	if on_alert == value:
		return
	on_alert = value
	alert_changed.emit(on_alert)

## Before the next enemies reach the fleet. 0 while they attack it, INF when none is coming.
func seconds_to_attack() -> float:
	var seconds = world.seconds_to_next_wave()
	var ships = get_tree().get_nodes_in_group(Groups.FLOCK)
	for enemy in get_tree().get_nodes_in_group(Groups.ENEMY):
		for ship in ships:
			seconds = minf(seconds, flight_time(enemy, enemy.global_position.distance_to(ship.global_position)))
	return seconds

## How long the enemy takes to come from that far
func flight_time(enemy: AbstractShip, distance: float) -> float:
	return maxf(distance - attack_distance, 0.0) / maxf(enemy.speed, 1.0)
