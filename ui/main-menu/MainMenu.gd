extends Control

const PROLOGUE_SCENE = "res://cinematics/prologue/Prologue.tscn"
const BACKGROUND_DRIFT_SPEED = Vector2(-12.0, -4.0)
const FADE_DURATION = 0.4

@onready var background: ParallaxBackground = $ParallaxBackground
@onready var play_button: Button = $CenterContainer/VBoxContainer/Buttons/Play
@onready var quit_button: Button = $CenterContainer/VBoxContainer/Buttons/Quit
@onready var fade: ColorRect = $Fade

var _starting = false

func _ready():
	# Quitting makes no sense in a browser tab
	if OS.has_feature("web"):
		quit_button.visible = false
	play_button.grab_focus()

	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, FADE_DURATION)

func _process(delta):
	background.scroll_offset += BACKGROUND_DRIFT_SPEED * delta

func _on_play_pressed():
	if _starting:
		return
	_starting = true
	var tween = create_tween()
	tween.tween_property(fade, "color:a", 1.0, FADE_DURATION)
	await tween.finished
	get_tree().change_scene_to_file(PROLOGUE_SCENE)

func _on_quit_pressed():
	get_tree().quit()
