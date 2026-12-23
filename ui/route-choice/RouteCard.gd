extends Button
class_name RouteCard

## One of the routes of RouteChoice: its illustration, what there is to win and to fear, what the jump costs.
## The one with the focus is lit, the others are dimmed. The mouse gives the focus too: only one is lit.

@onready var stage: Node2D = %Stage
@onready var title: Label = %Title
@onready var reward: Label = $VBox/Margin/Facts/RewardRow/Label
@onready var reward_icon: TextureRect = $VBox/Margin/Facts/RewardRow/Icon
@onready var threat: Label = $VBox/Margin/Facts/ThreatRow/Label
@onready var cost: Label = %Cost
## Ships left behind, hidden when there is enough fuel
@onready var loss: Label = %Loss
@onready var animation_player: AnimationPlayer = $AnimationPlayer

## left_behind: how many ships the fleet would lose, short of fuel
func show_route(route: SectorRoute, left_behind: int):
	title.text = route.title
	reward.text = route.reward
	reward_icon.texture = route.reward_icon
	if route.reward_icon_color != &"":
		reward_icon.modulate = Palette.color(route.reward_icon_color)
	threat.text = route.threat
	if route.illustration != null:
		stage.add_child(route.illustration.instantiate())
	cost.text = "Costs %d" % route.fuel_cost
	loss.visible = left_behind > 0
	loss.text = "%d %s lost" % [left_behind, "ship" if left_behind == 1 else "ships"]

func _on_focus_entered():
	animation_player.play(&"focus")

func _on_focus_exited():
	animation_player.play_backwards(&"focus")
