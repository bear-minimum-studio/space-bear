extends Control

## "Sector N", big on screen while the pilot arrives in a sector, then gone:
## the HUD keeps only a small reminder under the minimap.
## The whole show is keyed in the AnimationPlayer.

@onready var title: Label = %Title
@onready var animation_player: AnimationPlayer = $AnimationPlayer

## When it starts to fade out in the animation
const FADE_OUT_TIME = 2.7

func _ready():
	Events.dialogue.connect(_on_dialogue)

## The characters talk: it leaves them the screen
func _on_dialogue(_text: String):
	if Dialogue.enabled and animation_player.is_playing() and animation_player.current_animation_position < FADE_OUT_TIME:
		animation_player.seek(FADE_OUT_TIME)

func announce(sector_name: String):
	title.text = sector_name
	animation_player.stop()
	animation_player.play(&"announce")
