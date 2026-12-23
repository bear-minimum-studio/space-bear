extends Button
class_name RouteCard

## One of the routes of RouteChoice: its illustration, what there is to win and to fear, what the jump costs.
## The one with the focus is lit, the others are dimmed. The mouse gives the focus too: only one is lit.

@onready var stage: Node2D = %Stage
@onready var title: Label = %Title
@onready var reward: Label = $VBox/Margin/Facts/RewardRow/Label
@onready var reward_icon: TextureRect = $VBox/Margin/Facts/RewardRow/Icon
@onready var threat: Label = $VBox/Margin/Facts/ThreatRow/Label
@onready var cost: FuelGauge = %Cost
## Ships left behind, hidden when there is enough fuel
@onready var loss: Control = %Loss
@onready var loss_label: Label = $VBox/Margin/Facts/CostRow/Loss/Label
@onready var animation_player: AnimationPlayer = $AnimationPlayer

## left_behind: how many ships the fleet would lose, short of fuel
func show_route(route: SectorRoute, fuel: int, left_behind: int):
	title.text = route.title
	reward.text = route.reward
	reward_icon.texture = route.reward_icon
	if route.reward_icon_color != &"":
		reward_icon.modulate = Palette.color(route.reward_icon_color)
	threat.text = route.threat
	if route.illustration != null:
		stage.add_child(route.illustration.instantiate())
	cost.show_units(route.fuel_cost, fuel)
	loss.visible = left_behind > 0
	loss_label.text = "-%d" % left_behind

func _on_focus_entered():
	animation_player.play(&"focus")

func _on_focus_exited():
	animation_player.play_backwards(&"focus")
