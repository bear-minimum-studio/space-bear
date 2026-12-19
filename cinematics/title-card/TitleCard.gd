extends Control

## The game's title, stamped on screen over the establishing shot of the first sector

const STAMP_DURATION = 0.45
const FADE_OUT_DURATION = 0.6

@onready var content: Control = $Center/Content
@onready var subtitle: Label = %Subtitle

## Stamps the title in, holds it, then fades it out. Resolves once it is gone.
func play(hold_duration: float):
	visible = true
	modulate.a = 1.0
	content.pivot_offset = content.size / 2.0
	content.scale = Vector2.ONE * 1.6
	content.modulate.a = 0.0
	subtitle.modulate.a = 0.0

	var tween = create_tween()
	tween.tween_property(content, "scale", Vector2.ONE, STAMP_DURATION) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(content, "modulate:a", 1.0, STAMP_DURATION * 0.6)
	tween.tween_property(subtitle, "modulate:a", 1.0, 0.5)
	tween.tween_interval(hold_duration)
	tween.tween_property(self, "modulate:a", 0.0, FADE_OUT_DURATION)
	await tween.finished
	visible = false
