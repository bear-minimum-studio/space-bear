extends Control

func _input(event):
	if not self.visible:
		return

	if event.is_action_pressed('restart'):
		Events.restart.emit()

## Space or a controller restart, on a touch screen it's the action button
func _process(_delta):
	if visible and InputMode.is_touch():
		$Panel/CenterContainer/VBoxContainer/Label2.text = "Tap the button to restart..."
