extends Control

## "Sector N", big on screen while the pilot arrives in a sector, then gone:
## the HUD keeps only a small reminder under the minimap.
## The whole show is keyed in the AnimationPlayer.

@onready var title: Label = %Title
@onready var animation_player: AnimationPlayer = $AnimationPlayer

func announce(sector_number: int):
	title.text = "Sector %d" % sector_number
	animation_player.stop()
	animation_player.play(&"announce")
