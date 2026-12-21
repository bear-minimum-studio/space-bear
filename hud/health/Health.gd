extends HBoxContainer

enum PlayerOrMothership {
	PLAYER,
	MOTHERSHIP
}
@export var player_or_mothership = PlayerOrMothership.PLAYER
@export var health_color = Color(1, 0.341176, 0.776471)
## In screen pixels
@export var health_bar_height = 3.0
@export var icon_material: Material

@onready var health_bar = $Bars/Health
@onready var ship_icon = $ShipIcon
@onready var shield_health_bar = $Bars/ShieldHealth
@onready var hurt_animation = $ShipIcon/HurtAnimation
## Its color pulses when health is low: the style is local to the scene, so this changes this bar only
@onready var health_fill: StyleBoxFlat = health_bar.get_theme_stylebox("fill")

## Below this health ratio, the health bar pulses to warn the player
const LOW_HEALTH_RATIO = 0.3
const LOW_HEALTH_TINT = Color(1.0, 0.25, 0.3)
const LOW_HEALTH_PULSE_DURATION = 0.35

var _low_health_tween: Tween

const icon_mapping = {
	PlayerOrMothership.PLAYER: preload("res://hud/health/vaisseau_joueur_ui.png"),
	PlayerOrMothership.MOTHERSHIP: preload("res://hud/health/mothership_ui.png"),
}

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
	ship_icon.texture = icon_mapping[player_or_mothership]
	ship_icon.material = icon_material
	health_fill.bg_color = health_color
	health_bar.custom_minimum_size.y = health_bar_height


func _on_hp_changed(health, max_health, difference):
	health_bar.max_value = max_health
	health_bar.value = health
	_update_low_health_warning(float(health) / float(max_health))

	if difference == 0:
		return
	elif difference > 0:
		hurt_animation.animate_heal(ship_icon)
	else:
		hurt_animation.animate_hurt(ship_icon)

func _on_shield_hp_changed(health, max_health, _difference):
	shield_health_bar.max_value = max_health
	shield_health_bar.value = health
	shield_health_bar.visible = max_health > 0

func _update_low_health_warning(ratio: float):
	var is_low = ratio > 0 and ratio <= LOW_HEALTH_RATIO
	if is_low == (_low_health_tween != null):
		return

	if _low_health_tween:
		_low_health_tween.kill()
		_low_health_tween = null
	health_fill.bg_color = health_color
	if is_low:
		_low_health_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		_low_health_tween.tween_property(health_fill, "bg_color", LOW_HEALTH_TINT, LOW_HEALTH_PULSE_DURATION)
		_low_health_tween.tween_property(health_fill, "bg_color", health_color, LOW_HEALTH_PULSE_DURATION)
