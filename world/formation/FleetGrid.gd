extends RefCounted
class_name FleetGrid

## Places behind the mothership, in rows of a few cells. A ship takes a block of cells
## that fits its size: a big one skips a row where too little room is left, and that room
## goes to the next small ship. Rows fill up from the front, each from its middle outward.

var columns: int
var _taken = {}

func _init(column_count: int):
	columns = column_count

## Takes the first free block of that many cells (x: across, y: rows) and returns it as a rect of cells
func take(block: Vector2i) -> Rect2i:
	block = fit(block)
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
				return rect
		row += 1
	return Rect2i()

## The block as it goes in the grid: no wider than a row
func fit(block: Vector2i) -> Vector2i:
	return Vector2i(clampi(block.x, 1, columns), maxi(block.y, 1))

## Takes these very cells
func occupy(rect: Rect2i):
	_take(rect)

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

## Each military ship goes to the edge of its row, the first ones first
func _spread_military(places: Array[Rect2i], roles: Array):
	var placed = []
	for i in places.size():
		if roles[i] == AbstractCivilianShip.FormationRole.MILITARY and places[i].size == Vector2i.ONE:
			_go_to_the_edge(places, i, placed)
			placed.append(i)

## Each small support ship goes to the middle of its row, the first ones first
func _gather_support(places: Array[Rect2i], roles: Array):
	var placed = _with_role(roles, AbstractCivilianShip.FormationRole.MILITARY)
	for i in places.size():
		if roles[i] == AbstractCivilianShip.FormationRole.SUPPORT and places[i].size == Vector2i.ONE:
			_go_to_the_middle(places, i, placed)
			placed.append(i)

## The big ships are slow targets: none of them, unless military, closes the march. When too few small ships
## are behind the last one, the closest ones go right behind it, the military ones of a row first.
## The support ships stay among the ones they help. Nobody moves when enough ships are there already.
func guard_rear(places: Array[Rect2i], roles: Array, count: int):
	var line = 0
	for i in places.size():
		if places[i].size != Vector2i.ONE and roles[i] != AbstractCivilianShip.FormationRole.MILITARY:
			line = maxi(line, places[i].end.y)
	if line == 0:
		return
	_occupy_only(places, [])
	var guards = range(places.size()).filter(func(i):
		return places[i].size == Vector2i.ONE and roles[i] != AbstractCivilianShip.FormationRole.SUPPORT)
	var missing = count - guards.filter(func(i): return places[i].position.y >= line).size()
	var ahead = guards.filter(func(i): return places[i].position.y < line)
	ahead.sort_custom(func(a, b):
		if places[a].position.y != places[b].position.y:
			return places[a].position.y > places[b].position.y
		var a_is_military = roles[a] == AbstractCivilianShip.FormationRole.MILITARY
		var b_is_military = roles[b] == AbstractCivilianShip.FormationRole.MILITARY
		return a_is_military and not b_is_military if a_is_military != b_is_military else a < b)
	for i in ahead.slice(0, maxi(missing, 0)):
		var row = line
		while _free_places(row, row).is_empty():
			row += 1
		var free = _free_places(row, row)
		free.sort_custom(func(a, b): return _off_center(a) < _off_center(b))
		_release(places[i])
		places[i] = free[0]
		_take(places[i])
	if missing > 0:
		_close_empty_rows(places)

## The ships behind a row that nobody is in anymore move up
func _close_empty_rows(places: Array[Rect2i]):
	var last_row = 0
	for place in places:
		last_row = maxi(last_row, place.end.y)
	for row in range(last_row - 1, -1, -1):
		if _free_places(row, row).size() == columns:
			for i in places.size():
				if places[i].position.y > row:
					places[i].position.y -= 1
	_occupy_only(places, [])

## Only that ship changes role: it swaps with one ship of its row at most, the others stay where they are
func settle(places: Array[Rect2i], roles: Array, index: int):
	if places[index].size != Vector2i.ONE:
		return
	var military = _with_role(roles, AbstractCivilianShip.FormationRole.MILITARY)
	match roles[index]:
		AbstractCivilianShip.FormationRole.MILITARY:
			military.erase(index)
			# Already as far out as it can: no need to cross the fleet to even out its sides
			var row = _small_ships_in_row(places, places[index].position.y)
			if row.any(func(i): return not i in military and _off_center(places[i]) > _off_center(places[index])):
				_go_to_the_edge(places, index, military)
		AbstractCivilianShip.FormationRole.SUPPORT:
			var support = _with_role(roles, AbstractCivilianShip.FormationRole.SUPPORT)
			support.erase(index)
			_go_to_the_middle(places, index, military + support)

## A small ship becomes that big: it grows over the cells around it, and the small ships that were there
## go right behind. The ships further back only move back a little, to make room: nobody moves up.
func grow(places: Array[Rect2i], roles: Array, index: int, size: Vector2i):
	var room = _room_to_grow(places, index, size)
	var pushed = []
	if room.has_area():
		places[index] = room
		pushed = range(places.size()).filter(func(i): return i != index and places[i].intersects(room))
		_occupy_only(places, pushed)
		if _free_places(room.position.y, room.end.y).size() < pushed.size():
			_insert_rows(places, _line_between_ships(places, pushed, room.end.y, false), 1, pushed)
	else:
		# Stuck between big ships: it gets rows of its own, as close as possible, right behind its row at best
		var line = _line_between_ships(places, [index], places[index].position.y + 1, true)
		_insert_rows(places, line, size.y, [index])
		@warning_ignore("integer_division")
		places[index] = Rect2i(Vector2i((columns - size.x) / 2, line), size)
	_occupy_only(places, pushed)
	# The military ones choose first
	var military = pushed.filter(func(i): return roles[i] == AbstractCivilianShip.FormationRole.MILITARY)
	for i in military + pushed.filter(func(other): return not other in military):
		places[i] = _closest_free_place(places[i], roles[i])
		_take(places[i])

## Where the ship can grow without touching another big one: over its own cell, as close to the middle
## as possible, and backward rather than forward. Empty if there is no room.
func _room_to_grow(places: Array[Rect2i], index: int, size: Vector2i) -> Rect2i:
	var best = Rect2i()
	var from = places[index].position
	for y in range(from.y, maxi(from.y - size.y, -1), -1):
		for x in range(maxi(from.x - size.x + 1, 0), mini(from.x, columns - size.x) + 1):
			var room = Rect2i(Vector2i(x, y), size)
			var blocked = range(places.size()).any(func(i):
				return i != index and places[i].size != Vector2i.ONE and places[i].intersects(room))
			if not blocked and (not best.has_area() or _off_center(room) < _off_center(best)):
				best = room
	return best

## The line between two rows the closest to that one that no big ship sits across, except the ignored ones
func _line_between_ships(places: Array[Rect2i], ignored: Array, from: int, forward_too: bool) -> int:
	var distance = 0
	while true:
		for line in ([from + distance, from - distance] if forward_too else [from + distance]):
			if line >= 0 and not range(places.size()).any(func(i):
				return not i in ignored and places[i].position.y < line and places[i].end.y > line):
				return line
		distance += 1
	return from

## Every ship from that line on moves back, except the ignored ones
func _insert_rows(places: Array[Rect2i], line: int, count: int, ignored: Array):
	for i in places.size():
		if not i in ignored and places[i].position.y >= line:
			places[i].position.y += count

func _occupy_only(places: Array[Rect2i], ignored: Array):
	_taken.clear()
	for i in places.size():
		if not i in ignored:
			_take(places[i])

func _free_places(first_row: int, last_row: int) -> Array:
	var free = []
	for row in range(first_row, last_row + 1):
		for column in columns:
			var place = Rect2i(column, row, 1, 1)
			if _is_free(place):
				free.append(place)
	return free

## In the closest row that has room, never further ahead. There, the role decides.
func _closest_free_place(place: Rect2i, role: int) -> Rect2i:
	var row = place.position.y
	while _free_places(row, row).is_empty():
		row += 1
	var free = _free_places(row, row)
	var score = {
		AbstractCivilianShip.FormationRole.MILITARY: func(other): return -_off_center(other),
		AbstractCivilianShip.FormationRole.SUPPORT: _off_center,
		AbstractCivilianShip.FormationRole.CIVILIAN: func(other): return absi(other.position.x - place.position.x),
	}[role]
	free.sort_custom(func(a, b): return score.call(a) < score.call(b))
	return free[0]

## Swaps with the small ship the farthest out in its row, except the settled ones,
## on the side of the fleet where the fewest of these are
func _go_to_the_edge(places: Array[Rect2i], index: int, settled: Array):
	# More of them on the right (> 0) or on the left (< 0)
	var balance = 0
	for i in settled:
		balance += _side(places[i])
	var best = index
	for other in _small_ships_in_row(places, places[index].position.y):
		if other in settled:
			continue
		var further = _off_center(places[other]) - _off_center(places[best])
		if further > 0.0 or (further == 0.0 and _side(places[other]) * balance < _side(places[best]) * balance):
			best = other
	_swap(places, index, best)

## Swaps with the small ship the closest to the middle of its row, except the settled ones
func _go_to_the_middle(places: Array[Rect2i], index: int, settled: Array):
	var best = index
	for other in _small_ships_in_row(places, places[index].position.y):
		if not other in settled and _off_center(places[other]) < _off_center(places[best]):
			best = other
	_swap(places, index, best)

func _with_role(roles: Array, role: int) -> Array:
	return range(roles.size()).filter(func(i): return roles[i] == role)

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
