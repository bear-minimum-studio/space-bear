extends EndScreen
class_name GameOver

## The last shot of a lost run: the wreck in slow motion between two black bars,
## and the last words heard on a radio full of static

enum Reasons {
	MOTHERSHIP_DIED,
	PLAYER_DIED,
}

@export_group("Pilot died")
@export var pilot_title = "Pilot down"
@export var pilot_speaker = "Commander"
@export_multiline var pilot_words = "Pilot? Pilot, do you copy? ...Please, answer."
@export_group("Mothership died")
@export var mothership_title = "Mothership lost"
@export var mothership_speaker = "Civilian"
@export_multiline var mothership_words = "The mothership is gone... Who do we follow now?"
## When there is no civilian left to say anything
@export var silence_speaker = "No signal"
@export var silence_words = "..."

@onready var title: Label = %Title
@onready var speaker: Label = %Speaker
@onready var words: Label = %Words
@onready var fate: Label = %Fate
@onready var portrait: TextureRect = %Portrait

func show_defeat(reason: Reasons, sector: int, civilians_left: int):
	var pilot_died = reason == Reasons.PLAYER_DIED
	title.text = pilot_title if pilot_died else mothership_title
	speaker.text = pilot_speaker if pilot_died else mothership_speaker
	words.text = pilot_words if pilot_died else mothership_words
	if not pilot_died and civilians_left == 0:
		speaker.text = silence_speaker
		words.text = silence_words
		portrait.self_modulate = Palette.color(&"slate")
	fate.text = "Sector %d  -  %s" % [sector, _fate_of(civilians_left)]
	visible = true

func _fate_of(civilians_left: int) -> String:
	if civilians_left == 0:
		return "no civilian left"
	return "%d civilian%s left on their own" % [civilians_left, "" if civilians_left == 1 else "s"]

func _process(delta):
	super(delta)
	if visible:
		# From the clock: the shader's own time is slowed down with the game
		portrait.material.set_shader_parameter("clock", fmod(Time.get_ticks_msec() / 1000.0, 100.0))
