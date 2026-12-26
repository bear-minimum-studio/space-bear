extends Control

@onready var resume_button = $MainMenu/Columns/VBoxContainer/Resume

func _unhandled_input(event):
	if not event.is_action_pressed("pause"):
		return
	if is_paused:
		is_paused = false
	elif not get_tree().paused:
		# Already paused by something else (the upgrade wheel, the warp screen): it is the one
		# that unpauses, a menu over it would resume the game too early
		is_paused = true

var is_paused = false:
	set(value):
		is_paused = value
		get_tree().paused = is_paused
		visible = is_paused
	get:
		return is_paused

func _on_resume_pressed():
	self.is_paused = false

func _on_quit_pressed():
	get_tree().quit()

func _on_visibility_changed():
	if visible:
		resume_button.grab_focus()
