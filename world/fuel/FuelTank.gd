extends Area2D
class_name FuelTank

## Fuel to steal: the pilot takes it by flying over it, whatever is still shooting around

@export_range(1, 10) var fuel = 1

func _on_body_entered(body: Node2D):
	if not body is Player or is_queued_for_deletion():
		return
	FlockResources.earn_fuel(fuel)
	Effects.show_fuel_gain(global_position, fuel)
	Events.fuel_collected.emit()
	queue_free()
