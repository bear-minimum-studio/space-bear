extends RefCounted
class_name FleetGrid

## Places behind the mothership, in rows of a few cells. A ship takes a block of cells
## that fits its size: a big one skips a row where too little room is left, and that room
## goes to the next small ship. Rows fill up from the front, each from its middle outward.

var columns: int
## Ships that took a place so far
var ship_count = 0
var _taken = {}

func _init(column_count: int):
	columns = column_count

## Takes the first free block of that many cells (x: across, y: rows) and returns it as a rect of cells
func take(block: Vector2i) -> Rect2i:
	block = Vector2i(clampi(block.x, 1, columns), maxi(block.y, 1))
	var starts = range(columns - block.x + 1)
	# The block closest to the middle of the row first
	var middle = (columns - block.x) / 2.0
	starts.sort_custom(func(a, b): return absf(a - middle) < absf(b - middle))
	var row = 0
	while true:
		for column in starts:
			var rect = Rect2i(column, row, block.x, block.y)
			if _is_free(rect):
				_take(rect)
				ship_count += 1
				return rect
		row += 1
	return Rect2i()

func _is_free(rect: Rect2i) -> bool:
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			if _taken.has(Vector2i(x, y)):
				return false
	return true

func _take(rect: Rect2i):
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			_taken[Vector2i(x, y)] = true

func _release(rect: Rect2i):
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			_taken.erase(Vector2i(x, y))

## Moves the ships within their rows, according to their roles: the big ones to the middle where they can,
## then the military ships to the edges and the support ones to the middle.
## Changes the places, given in the same order as the roles.
func arrange(places: Array[Rect2i], roles: Array):
	for i in places.size():
		if places[i].size.x > 1:
			_center(places, i)
	_spread_military(places, roles)
	_gather_support(places, roles)

## Moves a big ship to the middle of its rows. The small ships there take the room it leaves.
## It stays where it is if another big one is in the way.
func _center(places: Array[Rect2i], index: int):
	var from = places[index]
	@warning_ignore("integer_division")
	var to = Rect2i(Vector2i((columns - from.size.x) / 2, from.position.y), from.size)
	if _off_center(to) >= _off_center(from):
		return
	var in_the_way = range(places.size()).filter(func(i): return i != index and places[i].intersects(to))
	if in_the_way.any(func(i): return places[i].size != Vector2i.ONE):
		return
	_release(from)
	for i in in_the_way:
		_release(places[i])
	places[index] = to
	_take(to)
	for i in in_the_way:
		for x in range(from.position.x, from.end.x):
			var left = Rect2i(x, places[i].position.y, 1, 1)
			if _is_free(left):
				places[i] = left
				_take(left)
				break

## Each military ship swaps with the small ship the farthest out in its row,
## on the side of the fleet with the fewest of them
func _spread_military(places: Array[Rect2i], roles: Array):
	var placed = []
	# More of them on the right (> 0) or on the left (< 0)
	var balance = 0
	for i in places.size():
		if roles[i] != AbstractCivilianShip.FormationRole.MILITARY or places[i].size != Vector2i.ONE:
			continue
		var best = i
		for other in _small_ships_in_row(places, places[i].position.y):
			if other in placed:
				continue
			var further = _off_center(places[other]) - _off_center(places[best])
			if further > 0.0 or (further == 0.0 and _side(places[other]) * balance < _side(places[best]) * balance):
				best = other
		_swap(places, i, best)
		placed.append(i)
		balance += _side(places[i])

## Each small support ship swaps with the small ship the closest to the middle of its row
func _gather_support(places: Array[Rect2i], roles: Array):
	var placed = []
	for i in places.size():
		if roles[i] != AbstractCivilianShip.FormationRole.SUPPORT or places[i].size != Vector2i.ONE:
			continue
		var best = i
		for other in _small_ships_in_row(places, places[i].position.y):
			if other in placed or roles[other] == AbstractCivilianShip.FormationRole.MILITARY:
				continue
			if _off_center(places[other]) < _off_center(places[best]):
				best = other
		_swap(places, i, best)
		placed.append(i)

func _small_ships_in_row(places: Array[Rect2i], row: int) -> Array:
	return range(places.size()).filter(func(i): return places[i].size == Vector2i.ONE and places[i].position.y == row)

func _swap(places: Array[Rect2i], a: int, b: int):
	var place = places[a]
	places[a] = places[b]
	places[b] = place

## How far the place is from the middle of the row, in cells
func _off_center(place: Rect2i) -> float:
	return absf(place.position.x + place.size.x / 2.0 - columns / 2.0)

## 1 on the right of the grid, -1 on the left, 0 in the middle
func _side(place: Rect2i) -> int:
	return signi(place.position.x * 2 + place.size.x - columns)
