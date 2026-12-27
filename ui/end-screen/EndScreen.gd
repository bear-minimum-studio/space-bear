extends Control
class_name EndScreen

## Base of the screens shown once the run is over: an "intro" animation, keyed in the AnimationPlayer
## of each screen, and a restart on space, a click or a controller button

func _input(event):
	if not can_restart():
		return
	# On a touch screen, only the action button restarts: not a finger still playing
	if InputMode.is_touch() and event is InputEventMouse:
		return

	if event.is_action_pressed('restart'):
		Events.restart.emit()

## Only once the intro is over: whatever is pressed as the game ends must not skip what there is to read
func can_restart() -> bool:
	return visible and not $AnimationPlayer.is_playing()

## Space or a controller restart, on a touch screen it's the action button
func _process(_delta):
	if visible and InputMode.is_touch():
		$RestartHint.text = "Tap the button to restart..."

func _on_visibility_changed():
	# Also called as a visible screen enters the tree, before it is ready
	if not visible or not is_node_ready():
		return
	_play($AnimationPlayer, &"intro")
	_play($HintAnimation, &"blink")

## At its normal pace, even in the slow motion of the game over
func _play(player: AnimationPlayer, animation: StringName):
	player.stop()
	player.play(animation, -1, 1.0 / Engine.time_scale)
	# play() alone only applies the first keys at the next frame: until then,
	# the screen would be drawn as it is at the end of its intro
	player.advance(0)
