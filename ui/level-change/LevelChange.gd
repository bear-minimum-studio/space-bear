extends Control

## Between-sectors "warp" screen.
## Usage: await cover(...), swap the worlds behind it, then await reveal().

## During reveal, once the screen jumped into the new sector and starts fading out
signal jumped

const FADE_IN_DURATION = 0.35
const WORMHOLE_GROW_DURATION = 0.9
const CONTENT_FADE_DURATION = 0.3
const COUNT_UP_DURATION = 0.8
const HOLD_DURATION = 1.1
## Without summary, the wormhole spins on its own a moment before the jump
const NO_SUMMARY_HOLD_DURATION = 0.5
const JUMP_DURATION = 0.35
const FADE_OUT_DURATION = 0.45
const WORMHOLE_SPIN_SPEED = 1.2

const LOSS_COLOR = Color(1.0, 0.45, 0.5)
const NO_LOSS_COLOR = Color(0.55, 1.0, 0.7)

@onready var wormhole: Control = $Wormhole
@onready var worm: Sprite2D = $Wormhole/Worm
@onready var hole: Sprite2D = $Wormhole/Hole
@onready var band: Control = $Band
@onready var content: Control = $CenterContainer/Content
@onready var cleared_label: Label = %Cleared
@onready var title_label: Label = %Title
@onready var count_label: Label = %Count
@onready var losses_label: Label = %Losses
@onready var flash: ColorRect = $Flash

var _civilians_left = 0

func _process(_delta):
	if not visible:
		return
	# From the clock, not from the screen's own time: a warp started in another scene
	# goes on in this one without the wormhole jumping back to its start
	var seconds = Time.get_ticks_msec() / 1000.0
	worm.rotation = WORMHOLE_SPIN_SPEED * seconds
	hole.rotation = -WORMHOLE_SPIN_SPEED * 0.6 * seconds

## Fades the warp screen in. Resolves once the screen is fully covered.
func cover(cleared_sector: int, civilians_left: int, civilians_lost: int):
	var losses_text: String
	var losses_color: Color
	if civilians_lost > 0:
		losses_text = "%d lost in this sector" % civilians_lost
		losses_color = LOSS_COLOR
	elif civilians_lost < 0:
		losses_text = "%d rescued in this sector" % -civilians_lost
		losses_color = NO_LOSS_COLOR
	else:
		losses_text = "No civilian lost!"
		losses_color = NO_LOSS_COLOR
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

	content.modulate.a = 0.0
	band.modulate.a = 0.0
	flash.color.a = 0.0
	visible = true

	if instant:
		modulate.a = 1.0
		wormhole.scale = Vector2.ONE
		return

	modulate.a = 0.0
	wormhole.scale = Vector2.ONE * 0.2

	var tween = create_tween()
	tween.tween_property(self, "modulate:a", 1.0, FADE_IN_DURATION)
	tween.parallel().tween_property(wormhole, "scale", Vector2.ONE, WORMHOLE_GROW_DURATION) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished

## Shows the sector summary, then jumps through the wormhole and fades out.
## Without summary, there is no sector behind to sum up: it only jumps, after a short look at the wormhole.
func reveal(with_summary := true):
	var tween = create_tween()
	if with_summary:
		tween.tween_property(content, "modulate:a", 1.0, CONTENT_FADE_DURATION)
		tween.parallel().tween_property(band, "modulate:a", 1.0, CONTENT_FADE_DURATION)
		tween.tween_method(_set_count, 0, _civilians_left, COUNT_UP_DURATION) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_interval(HOLD_DURATION)
	else:
		tween.tween_interval(NO_SUMMARY_HOLD_DURATION)

	# Jump: the wormhole swallows the screen, then a flash into the new sector
	tween.tween_property(content, "modulate:a", 0.0, JUMP_DURATION)
	tween.parallel().tween_property(band, "modulate:a", 0.0, JUMP_DURATION)
	tween.parallel().tween_property(wormhole, "scale", Vector2.ONE * 4.0, JUMP_DURATION) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(flash, "color:a", 0.9, JUMP_DURATION) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(jumped.emit)
	tween.tween_property(self, "modulate:a", 0.0, FADE_OUT_DURATION)
	await tween.finished
	visible = false

func _set_count(value: int):
	count_label.text = "%d" % value
