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
