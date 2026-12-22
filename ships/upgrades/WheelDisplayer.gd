extends Control

@export_range(0.0, 1000.0, 10.0) var ms_time_before_selection = 300.0
@onready var ship_upgrade_wheel = $SelectionWheel

var saved_mouse_position: Vector2

## Gives the elements to show, asked each time the wheel opens so that they are never out of date.
## The wheel stays closed when there are none.
var elements_provider: Callable

var _enough_time_elapsed = false

signal upgrade_selected

signal opening_upgrades
signal closing_upgrades

func _input(event):
	if event.is_action_pressed("upgrade"):
		var elements = elements_provider.call()
		if elements.is_empty():
			return

		process_mode = Node.PROCESS_MODE_ALWAYS
		get_tree().paused = true
		_start_timer()
		ship_upgrade_wheel.show_and_init(elements)
		
		self.opening_upgrades.emit()

	if ship_upgrade_wheel.visible and event.is_action_released("upgrade"):
		get_tree().paused = false
		process_mode = Node.PROCESS_MODE_INHERIT

		if ship_upgrade_wheel.selected != null:
			if _enough_time_elapsed:
				self.upgrade_selected.emit(ship_upgrade_wheel.selected)
	
		ship_upgrade_wheel.hide()
		self.closing_upgrades.emit()


func _start_timer():
	_enough_time_elapsed = false
	await self.get_tree().create_timer(ms_time_before_selection / 1000).timeout
	_enough_time_elapsed = true

## Moves the mouse cursor to the center of the screen
## and puts it back to the original position after wheel is closed
func _on_visibility_changed():
	if ship_upgrade_wheel.visible:
		saved_mouse_position = get_viewport().get_mouse_position()
		Helpers.set_mouse_position(self, Helpers.get_screen_center(self))
		ship_upgrade_wheel.process_mode = Node.PROCESS_MODE_ALWAYS
	else:
		Helpers.set_mouse_position(self, saved_mouse_position)
		ship_upgrade_wheel.process_mode = Node.PROCESS_MODE_DISABLED
