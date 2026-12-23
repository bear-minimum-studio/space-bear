extends EndScreen
class_name LevelEnd

## The fleet reaches its new home: the ships that are left fly in above the planet,
## and the civilians are counted one by one, the lost ones staying in the dark

## From the best one to the worst one: the first whose share of civilians is reached is shown
@export var endings: Array[Ending] = []
@export var civilian_icon: Texture2D
## Room for the bears, whatever their number: they get smaller to fit in it
@export var seats_area = Vector2(400, 32)
@export var max_seat_size = 13
## Any smaller, a bear is no longer recognizable
@export var min_seat_size = 7

## How far the count of the civilians is, from 0 to 1, keyed by the intro
@export_range(0.0, 1.0) var count_progress = 1.0:
	set(value):
		count_progress = value
		if is_node_ready():
			_light_up(roundi(_saved * count_progress))

## Has to be the separation of the Seats container
const SEAT_GAP = 2

@onready var backdrop: Control = $Backdrop
@onready var escorts: Node2D = %Escorts
@onready var title: Label = %Title
@onready var ending_text: Label = %EndingText
@onready var saved_label: Label = %Saved
@onready var seats: HFlowContainer = %Seats
@onready var record_label: Label = %Record

var _saved = 0
var _total = 0
var _civilians_per_seat = 1

## left_behind: never brought back to the fleet.
## best: the most civilians saved in the runs before this one, 0 if there are none.
func show_result(saved: int, lost: int, left_behind: int, best: int):
	var total = saved + lost + left_behind
	var ending = ending_for(saved, total)
	_saved = saved
	_total = total
	title.text = ending.title
	ending_text.text = ending.text
	saved_label.text = _summary(saved, lost, left_behind)
	record_label.visible = saved > 0 or best > 0
	record_label.text = "New record!" if saved > best else "Best: %d" % best
	var light = ending.light
	backdrop.modulate = Color(light, light, light)
	_show_escorts(float(saved) / total if total > 0 else 0.0)
	_add_seats(total)
	# Plays the intro again if the screen was already there
	visible = false
	visible = true

func _summary(saved: int, lost: int, left_behind: int) -> String:
	var parts = ["%d civilian%s saved" % [saved, "" if saved == 1 else "s"]]
	if lost > 0:
		parts.append("%d lost" % lost)
	if left_behind > 0:
		parts.append("%d left behind" % left_behind)
	return ", ".join(parts)

func ending_for(saved: int, total: int) -> Ending:
	var share = float(saved) / total if total > 0 else 0.0
	for ending in endings:
		if share >= ending.min_share:
			return ending
	return endings.back()

## As many ships behind the mothership as the share of the civilians that is left
func _show_escorts(share: float):
	var shown = ceili(share * escorts.get_child_count())
	for ship in escorts.get_children():
		ship.visible = ship.get_index() < shown

## One bear for each civilian the pilot could save, as big as the room allows.
## When there are too many of them to be seen, each bear stands for several civilians.
func _add_seats(total: int):
	for seat in seats.get_children():
		# Out of the container right away, so that it does not lay out the old ones too
		seats.remove_child(seat)
		seat.queue_free()
	_civilians_per_seat = maxi(1, ceili(float(total) / _seats_that_fit(min_seat_size)))
	var count = ceili(float(total) / _civilians_per_seat)
	var seat_size = max_seat_size
	while seat_size > min_seat_size and _seats_that_fit(seat_size) < count:
		seat_size -= 1
	for i in count:
		var seat = TextureRect.new()
		seat.texture = civilian_icon
		seat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		seat.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		seat.custom_minimum_size = Vector2.ONE * seat_size
		seat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seats.add_child(seat)

	# Rows of the same length, instead of full ones and a short last one
	var cell = seat_size + SEAT_GAP
	var rows = maxi(1, ceili(float(count) / _seats_per_row(seat_size)))
	seats.custom_minimum_size = Vector2(ceili(float(count) / rows) * cell - SEAT_GAP, seats_area.y)
	_light_up(0)

func _seats_per_row(seat_size: int) -> int:
	return floori((seats_area.x + SEAT_GAP) / (seat_size + SEAT_GAP))

func _seats_that_fit(seat_size: int) -> int:
	return _seats_per_row(seat_size) * floori((seats_area.y + SEAT_GAP) / (seat_size + SEAT_GAP))

func _light_up(civilians: int):
	# A bear standing for several civilians is only lit when they are all there:
	# the losses always show. But as long as someone is left, one bear is.
	var lit = floori(float(civilians) / _civilians_per_seat)
	if civilians == _total:
		lit = seats.get_child_count()
	elif civilians > 0:
		lit = maxi(lit, 1)
	var lost_color = Palette.color(&"slate", 0.75)
	for seat in seats.get_children():
		seat.modulate = Color.WHITE if seat.get_index() < lit else lost_color
