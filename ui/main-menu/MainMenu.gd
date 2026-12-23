extends Control

const PROLOGUE_SCENE = "res://cinematics/prologue/Prologue.tscn"
const BACKGROUND_DRIFT_SPEED = Vector2(-12.0, -4.0)

@onready var background: ParallaxBackground = $ParallaxBackground
@onready var play_button: Button = $CenterContainer/VBoxContainer/Buttons/Play
@onready var quit_button: Button = $CenterContainer/VBoxContainer/Buttons/Quit
## Fades in on its own, fades out to leave: keyed in the scene
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _starting = false

func _ready():
	var requested_scene = SectorLink.requested_scene()
	if requested_scene != "":
		# The menu stays black: its fade in has not started. Not right now: the tree is still being set up.
		_starting = true
		get_tree().change_scene_to_file.call_deferred(requested_scene)
		return

	# Quitting makes no sense in a browser tab
	if OS.has_feature("web"):
		quit_button.visible = false
	play_button.grab_focus()

func _process(delta):
	background.scroll_offset += BACKGROUND_DRIFT_SPEED * delta

func _on_play_pressed():
	if _starting:
		return
	_starting = true
	animation_player.play(&"fade_out")
	await animation_player.animation_finished
	get_tree().change_scene_to_file(PROLOGUE_SCENE)

func _on_quit_pressed():
	get_tree().quit()
