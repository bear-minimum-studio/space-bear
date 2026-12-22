extends Control
class_name EndScreen

## Base of the screens shown once the run is over: a title, and a restart on space, a click or a controller button

func _input(event):
	# A click to shoot as the game ends must not restart it right away
	if not visible or not $RestartDelay.is_stopped():
		return

	if event.is_action_pressed('restart'):
		Events.restart.emit()

## Space or a controller restart, on a touch screen it's the action button
func _process(_delta):
	if visible and InputMode.is_touch():
		$Panel/CenterContainer/VBoxContainer/RestartHint.text = "Tap the button to restart..."

func _on_visibility_changed():
	if visible:
		$RestartDelay.start()
