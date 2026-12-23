extends Control

## Between-sectors "warp" screen.
## Usage: await cover(...), swap the worlds behind it, then await reveal().
## Its whole choreography is keyed in the AnimationPlayer: "cover", then "summary" and "jump",
## or "jump_alone" without summary, a short look at the wormhole before the jump. The jumps emit jumped.
## Here, only the texts and the wormhole's spin.

## During reveal, once the screen jumped into the new sector and starts fading out
signal jumped

const WORMHOLE_SPIN_SPEED = 1.2

const LOSS_COLOR = Color(1.0, 0.45, 0.5)
const NO_LOSS_COLOR = Color(0.55, 1.0, 0.7)

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var worm: Sprite2D = $Wormhole/Worm
@onready var hole: Sprite2D = $Wormhole/Hole
@onready var cleared_label: Label = %Cleared
@onready var title_label: Label = %Title
@onready var count_label: Label = %Count
@onready var losses_label: Label = %Losses

var _civilians_left = 0

## How far the civilians count is, from 0 to 1, keyed by the summary
@export var count_progress = 0.0:
	set(value):
		count_progress = value
		if is_node_ready():
			_set_count(roundi(_civilians_left * count_progress))

func _ready():
	# A warp picked up from another scene is drawn before this screen's first _process:
	# without this, that frame would show the wormhole back at its start
	_spin_wormhole()

func _process(_delta):
	if not visible:
		return
	_spin_wormhole()

## From the clock, not from the screen's own time: a warp started in another scene
## goes on in this one without the wormhole jumping back to its start
func _spin_wormhole():
	var seconds = Time.get_ticks_msec() / 1000.0
	worm.rotation = WORMHOLE_SPIN_SPEED * seconds
	hole.rotation = -WORMHOLE_SPIN_SPEED * 0.6 * seconds

## Fades the warp screen in. Resolves once the screen is fully covered.
func cover(cleared_sector: int, civilians_left: int, civilians_lost: int, civilians_rescued: int):
	var news = []
	if civilians_rescued > 0:
		news.append("%d rescued" % civilians_rescued)
	if civilians_lost > 0:
		news.append("%d lost" % civilians_lost)
	var losses_text = "No civilian lost!" if news.is_empty() else ", ".join(news) + " in this sector"
	var losses_color = LOSS_COLOR if civilians_lost > 0 else NO_LOSS_COLOR
	await cover_with(
		"Sector %d cleared" % cleared_sector,
		"Warping to sector %d" % (cleared_sector + 1),
		civilians_left, losses_text, losses_color)

## Same as cover, with custom texts. With instant, the screen is covered right away,
## to pick up a warp that started in another scene.
func cover_with(header: String, title: String, civilians_left: int, losses_text: String, losses_color: Color, instant := false):
	_civilians_left = civilians_left
	cleared_label.text = header
	title_label.text = title
	_set_count(0)
	losses_label.text = losses_text
	losses_label.add_theme_color_override("font_color", losses_color)

	animation_player.play(&"cover")
	if instant:
		animation_player.seek(animation_player.current_animation_length, true)
		return
	await animation_player.animation_finished

## Ships were left behind for want of fuel. Called after cover, before the summary shows up.
func add_left_behind(civilians_left: int, ships: int, passengers: int):
	_civilians_left = civilians_left
	losses_label.text += "\nOut of fuel: %d %s left behind, %d aboard" % [ships, "ship" if ships == 1 else "ships", passengers]
	losses_label.add_theme_color_override("font_color", LOSS_COLOR)

## Shows the sector summary, then jumps through the wormhole and fades out.
## Without summary, there is no sector behind to sum up: it only jumps, after a short look at the wormhole.
func reveal(with_summary := true):
	if with_summary:
		animation_player.play(&"summary")
		await animation_player.animation_finished
		animation_player.play(&"jump")
	else:
		animation_player.play(&"jump_alone")
	await animation_player.animation_finished

func _set_count(value: int):
	count_label.text = "%d" % value
