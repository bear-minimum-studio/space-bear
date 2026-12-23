extends Node

const initial_resources = 0
var resources = initial_resources

signal resources_change

## Burnt by the jumps between sectors (see SectorRoute)
const initial_fuel = 4
var fuel = initial_fuel

signal fuel_change

func spend_resource(amount: int):
	resources -= amount
	resources_change.emit()

func get_resources():
	return resources

func earn_resources(amount: int):
	resources += amount
	resources_change.emit()

func reset():
	resources = initial_resources
	set_fuel(initial_fuel)

func earn_fuel(amount: int):
	set_fuel(fuel + amount)

func set_fuel(amount: int):
	fuel = maxi(amount, 0)
	fuel_change.emit()
