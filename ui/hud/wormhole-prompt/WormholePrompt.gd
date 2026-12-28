extends Control
## "Get in the wormhole!" in the middle of the screen, once the whole fleet is through
## and until the pilot follows it

@onready var animation_player = $AnimationPlayer

func _ready():
	hide()
	Events.pilot_must_jump.connect(_on_pilot_must_jump)
	Events.pilot_jumping.connect(hide)

func _on_pilot_must_jump():
	show()
	Helpers.restart_animation(animation_player, &"pulse")
