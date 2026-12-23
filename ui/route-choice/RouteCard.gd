extends Button
class_name RouteCard

## One of the routes of RouteChoice

@onready var title: Label = %Title
@onready var description: Label = %Description
@onready var reward: Label = %Reward
@onready var threat: Label = %Threat
@onready var cost: Label = %Cost
@onready var outcome: Label = %Outcome

## left_behind: how many ships the fleet would lose, short of fuel
func show_route(route: SectorRoute, fuel: int, left_behind: int):
	title.text = route.title
	description.text = route.description
	reward.text = route.reward
	threat.text = route.threat
	cost.text = "Jump: %d fuel" % route.fuel_cost
	outcome.text = "%d left after it" % (fuel - route.fuel_cost) if left_behind == 0 \
		else "Not enough! Ships left behind: %d" % left_behind
