extends Control

## The game's title, shown over the establishing shot of the first sector.
## Its appearance and its fade out are keyed in the AnimationPlayer; only the hold depends on the shot.

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var hold_timer: Timer = $HoldTimer

## Shows the title, holds it, then fades it out. Resolves once it is gone.
func play(hold_duration: float):
	visible = true
	animation_player.play(&"stamp")
	await animation_player.animation_finished
	hold_timer.start(hold_duration)
	await hold_timer.timeout
	animation_player.play(&"fade_out")
	await animation_player.animation_finished
