extends "res://ships/civilians/AbstractCivilianShip.gd"

class_name MotherShip

func _on_health_system_hp_changed(health, max_health, difference):
	super(health, max_health, difference)
	Events.mothership_hp_changed.emit(health, max_health, difference)

func _on_dead():
	super._on_dead()
	ship.visible = false
	flammes.visible = false


func _on_shield_shield_hp_changed(shield_hp, shield_max_hp, difference):
	Events.mothership_shield_hp_changed.emit(shield_hp, shield_max_hp, difference)
