extends Sprite2D

signal animation_done

@export var hit_ship_color: Color = Color("#ffcf4d")
@export var hit_shield_color: Color = Color("#836dff")
## A shield rings higher than a hull
@export var shield_pitch_scale = 1.5

## With bullets raining everywhere, impact sounds would pile up into noise: past one impact
## sound in that many milliseconds, the next impacts stay silent
const MIN_MSEC_BETWEEN_SOUNDS = 50

static var _last_sound_msec = -MIN_MSEC_BETWEEN_SOUNDS

@onready var animation_player = $AnimationPlayer
@onready var sparks: CPUParticles2D = $Sparks
@onready var hit_sound: AudioStreamPlayer2D = $HitSound

func _ready():
	self.visible = false

func adapt_style_then_play(hit_body: Node2D):
	# Adapt the style
	if hit_body is Shield:
		self.modulate = Color(hit_shield_color)
		hit_sound.pitch_scale = shield_pitch_scale
	else:
		self.modulate = Color(hit_ship_color)
		self.scale = 0.5 * Vector2.ONE
		
	# Play the animation
	self.visible = true
	animation_player.play("Explode")
	sparks.restart()
	_play_sound()

func _play_sound():
	var now = Time.get_ticks_msec()
	if now - _last_sound_msec < MIN_MSEC_BETWEEN_SOUNDS:
		return
	_last_sound_msec = now
	hit_sound.play()

func _on_animation_player_animation_finished(_anim_name):
	# The bullet goes away with its impact: let the sparks and the sound end first
	if hit_sound.playing:
		await hit_sound.finished
	if sparks.emitting:
		await sparks.finished
	animation_done.emit()
