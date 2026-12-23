extends Control
class_name RouteChoice

## Over the warp screen, when several routes lead to the next sector: the player picks one.
## Usage: var route = await choose(...)

## The choice is on screen: pick() can be called
signal opened(routes: Array[SectorRoute])
signal picked(route: SectorRoute)

const CARD_SCENE = preload("res://ui/route-choice/RouteCard.tscn")
## The cards ignore the player for that long: a button held from the fight must not pick a route
const GUARD_SECONDS = 0.6

@onready var cards: HBoxContainer = %Cards
## The fuel of the fleet
@onready var fuel_label: Label = %Fuel
## What the jumps after this one take, hidden when they take none
@onready var later_label: Label = %Later
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _routes: Array[SectorRoute] = []

## fuel_needed_later: what the jumps after this one will cost, at least.
## left_behind: how many ships a route would leave behind, short of fuel.
func choose(routes: Array[SectorRoute], fuel: int, fuel_needed_later: int, left_behind: Callable) -> SectorRoute:
	_routes = routes
	fuel_label.text = str(fuel)
	later_label.text = "The next jumps take %d more fuel, or we leave ships behind" % fuel_needed_later
	later_label.visible = fuel_needed_later > 0
	for card in cards.get_children():
		cards.remove_child(card)
		card.queue_free()
	for route in routes:
		var card: RouteCard = CARD_SCENE.instantiate()
		cards.add_child(card)
		card.show_route(route, left_behind.call(route))
		card.pressed.connect(pick.bind(route))
		card.disabled = true
	visible = true
	animation_player.play(&"open")
	cards.get_child(0).grab_focus()
	_open.call_deferred()
	var route = await picked
	visible = false
	return route

func _open():
	opened.emit(_routes)
	await get_tree().create_timer(GUARD_SECONDS).timeout
	if not visible:
		return
	for card in cards.get_children():
		card.disabled = false

func pick(route: SectorRoute):
	if visible:
		picked.emit(route)
