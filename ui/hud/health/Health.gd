extends HBoxContainer

enum PlayerOrMothership {
	PLAYER,
	MOTHERSHIP
}
## Whose health it follows
@export var player_or_mothership = PlayerOrMothership.PLAYER
@export var icon: Texture2D
## In screen pixels
@export var health_bar_height = 3.0

## When health is low, the bar pulses to warn the player
@export_group("Low health", "low_health")
## Share of the health below which it does
@export_range(0.0, 1.0, 0.05) var low_health_ratio = 0.3
@export var low_health_tint = Color(1.0, 0.25, 0.3)
## Seconds to turn to that color, and as long to come back
@export_range(0.05, 2.0, 0.05) var low_health_pulse_duration = 0.35

@onready var health_bar = $Bars/Health
@onready var ship_icon = $ShipIcon
@onready var shield_health_bar = $Bars/ShieldHealth
@onready var hurt_animation = $ShipIcon/HurtAnimation
## Its color pulses when health is low: a copy of the style of the theme, so this changes this bar only
@onready var health_fill: StyleBoxFlat = health_bar.get_theme_stylebox("fill").duplicate()
@onready var health_color = health_fill.bg_color

var _low_health_tween: Tween

const event_hp_mapping = {
	PlayerOrMothership.PLAYER: "player_hp_changed",
	PlayerOrMothership.MOTHERSHIP: "mothership_hp_changed",
}

const event_shield_hp_mapping = {
	PlayerOrMothership.PLAYER: "player_shield_hp_changed",
	PlayerOrMothership.MOTHERSHIP: "mothership_shield_hp_changed",
}

func _ready():
	Events.connect(event_hp_mapping[player_or_mothership], _on_hp_changed)
	Events.connect(event_shield_hp_mapping[player_or_mothership], _on_shield_hp_changed)
	ship_icon.texture = icon
	health_bar.add_theme_stylebox_override("fill", health_fill)
	health_bar.custom_minimum_size.y = health_bar_height


func _on_hp_changed(health, max_health, difference):
	health_bar.max_value = max_health
	health_bar.value = health
	_update_low_health_warning(float(health) / float(max_health))

	hurt_animation.react(difference)

func _on_shield_hp_changed(health, max_health, _difference):
	shield_health_bar.max_value = max_health
	shield_health_bar.value = health
	shield_health_bar.visible = max_health > 0

func _update_low_health_warning(ratio: float):
	var is_low = ratio > 0 and ratio <= low_health_ratio
	if is_low == (_low_health_tween != null):
		return

	if _low_health_tween:
		_low_health_tween.kill()
		_low_health_tween = null
	health_fill.bg_color = health_color
	if is_low:
		_low_health_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		_low_health_tween.tween_property(health_fill, "bg_color", low_health_tint, low_health_pulse_duration)
		_low_health_tween.tween_property(health_fill, "bg_color", health_color, low_health_pulse_duration)
