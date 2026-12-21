extends Control

## The game's title, stamped on screen over the establishing shot of the first sector.
## The stamp and the fade out are keyed in the AnimationPlayer; only the hold depends on the shot.

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var hold_timer: Timer = $HoldTimer

## Stamps the title in, holds it, then fades it out. Resolves once it is gone.
func play(hold_duration: float):
	# "stamp" shows the title itself: with visible = true here, the title would be drawn
	# for one frame at its full size and opacity, before the animation's first frame
	animation_player.play(&"stamp")
	await animation_player.animation_finished
	hold_timer.start(hold_duration)
	await hold_timer.timeout
	animation_player.play(&"fade_out")
	await animation_player.animation_finished
