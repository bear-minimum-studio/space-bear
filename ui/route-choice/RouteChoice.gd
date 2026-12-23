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
@onready var description: Label = %Description
## The fuel of the fleet: what the route with the focus burns is empty
@onready var fuel_gauge: FuelGauge = %Fuel
## What the jumps after this one take: what the fleet would lack, with that route, is empty
@onready var later_gauge: FuelGauge = %Later
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var _routes: Array[SectorRoute] = []
var _fuel = 0
var _fuel_needed_later = 0

## fuel_needed_later: what the jumps after this one will cost, at least.
## left_behind: how many ships a route would leave behind, short of fuel.
func choose(routes: Array[SectorRoute], fuel: int, fuel_needed_later: int, left_behind: Callable) -> SectorRoute:
	_routes = routes
	_fuel = fuel
	_fuel_needed_later = fuel_needed_later
	for card in cards.get_children():
		cards.remove_child(card)
		card.queue_free()
	for route in routes:
		var card: RouteCard = CARD_SCENE.instantiate()
		cards.add_child(card)
		card.show_route(route, fuel, left_behind.call(route))
		card.pressed.connect(pick.bind(route))
		card.focus_entered.connect(_preview.bind(route))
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

## What the route with the focus would do to the fuel of the fleet
func _preview(route: SectorRoute):
	var left = maxi(_fuel - route.fuel_cost, 0)
	description.text = route.description
	fuel_gauge.show_units(_fuel, left)
	later_gauge.show_units(_fuel_needed_later, left)
