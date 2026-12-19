extends Node2D

## Marks a drifting asteroid as a threat: a hot glow pulsing under it
## and a burning trail behind it, like a meteor.
## The glow, its pulse, the look of the trail and the fading out live in the scene:
## only the trail's points, where the asteroid has been, are laid here.
## Hidden and idle until ignite().

const TRAIL_POINTS = 30
## Seconds between two points of the trail
const TRAIL_STEP = 0.08

@onready var trail: Line2D = $Trail
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _step_time = 0.0

func _ready():
	set_process(false)

## Starts burning, from where the asteroid is
func ignite():
	trail.clear_points()
	visible = true
	set_process(true)
	animation_player.play(&"pulse")

func is_burning() -> bool:
	return is_processing()

func _process(delta):
	_step_time += delta
	if _step_time >= TRAIL_STEP:
		_step_time = 0.0
		trail.add_point(global_position)
		if trail.get_point_count() > TRAIL_POINTS:
			trail.remove_point(0)
	# The newest point follows the asteroid smoothly
	if trail.get_point_count() > 0:
		trail.set_point_position(trail.get_point_count() - 1, global_position)

## No longer a threat: fades away, then is gone
func extinguish():
	if not is_burning():
		return
	set_process(false)
	animation_player.play(&"extinguish")
