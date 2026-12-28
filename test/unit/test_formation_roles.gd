extends TestCase

## Where the ships go in the rows of the formation, according to their role

const CIVILIAN = AbstractCivilianShip.FormationRole.CIVILIAN
const MILITARY = AbstractCivilianShip.FormationRole.MILITARY
const SUPPORT = AbstractCivilianShip.FormationRole.SUPPORT
const SMALL = Vector2i.ONE
const BIG = Vector2i(2, 2)

var grid: FleetGrid

## The places of these ships, given as [role, size], in rows of 4
func _arrange(ships: Array) -> Array[Rect2i]:
	grid = FleetGrid.new(4)
	var places: Array[Rect2i] = []
	for ship in ships:
		places.append(grid.take(ship[1]))
	var rows = places.map(func(place): return place.position.y)
	grid.arrange(places, ships.map(func(ship): return ship[0]))
	assert_eq(places.map(func(place): return place.position.y), rows, "every ship stays in its row")
	for i in places.size():
		assert_true(places[i].position.x >= 0 and places[i].end.x <= 4, "ship %d is in the grid" % i)
		for j in range(i + 1, places.size()):
			assert_false(places[i].intersects(places[j]), "ships %d and %d overlap" % [i, j])
	return places

func _columns(places: Array) -> Array:
	return places.map(func(place): return place.position.x)

func test_military_ships_on_the_edges_and_support_in_the_middle():
	var columns = _columns(_arrange([[MILITARY, SMALL], [MILITARY, SMALL], [SUPPORT, SMALL], [SUPPORT, SMALL]]))
	var edges = columns.slice(0, 2)
	edges.sort()
	assert_eq(edges, [0, 3])
	columns = _columns(_arrange([[CIVILIAN, SMALL], [CIVILIAN, SMALL], [CIVILIAN, SMALL], [SUPPORT, SMALL]]))
	assert_true(columns[3] in [1, 2], "the support ship is in the middle")

func test_a_third_military_ship_goes_inside():
	var columns = _columns(_arrange([[MILITARY, SMALL], [MILITARY, SMALL], [MILITARY, SMALL], [CIVILIAN, SMALL]]))
	columns.sort()
	assert_eq(columns, [0, 1, 2, 3])

func test_military_ships_of_several_rows_guard_both_sides():
	var ships = []
	for row in 4:
		ships.append_array([[MILITARY, SMALL], [CIVILIAN, SMALL], [CIVILIAN, SMALL], [CIVILIAN, SMALL]])
	var places = _arrange(ships)
	var columns = _columns([places[0], places[4], places[8], places[12]])
	assert_eq(columns.count(0), 2)
	assert_eq(columns.count(3), 2)

func test_a_big_ship_goes_to_the_middle_and_leaves_the_edges():
	var places = _arrange([[MILITARY, SMALL], [SUPPORT, BIG], [MILITARY, SMALL], [CIVILIAN, SMALL], [CIVILIAN, SMALL]])
	assert_eq(places[1], Rect2i(1, 0, 2, 2))
	assert_true(places[0].position.x in [0, 3])

func test_a_ship_joining_later_takes_a_free_place():
	var places = _arrange([[MILITARY, SMALL], [SUPPORT, BIG]])
	for i in 6:
		var place = grid.take(SMALL)
		assert_false(places.any(func(other): return other.intersects(place)), "place %s is free" % place)
		places.append(place)

## Whatever the fleet looks like and whoever grows: no overlap, nobody moves up
func test_a_ship_can_grow_anywhere():
	var random = RandomNumberGenerator.new()
	random.seed = 7
	for run in 60:
		var ships = []
		for i in 18:
			ships.append([random.randi_range(0, 2), BIG if random.randf() < 0.25 else SMALL])
		var arranged = _arrange(ships)
		for index in ships.size():
			if ships[index][1] == BIG:
				continue
			var places = arranged.duplicate()
			var roles = ships.map(func(ship): return ship[0])
			roles[index] = SUPPORT
			FleetGrid.new(4).grow(places, roles, index, BIG)
			assert_eq(places[index].size, BIG)
			for i in places.size():
				assert_true(places[i].position.x >= 0 and places[i].end.x <= 4, "in the grid")
				assert_true(i == index or places[i].position.y >= arranged[i].position.y, "ship %d moved up" % i)
				for j in range(i + 1, places.size()):
					assert_false(places[i].intersects(places[j]), "run %d, ship %d: %s and %s overlap" % [run, index, places[i], places[j]])

## Next to a big ship, on the edge: the fleet opens right behind its row, the front stays in front
func test_a_stuck_ship_grows_right_behind_its_row():
	var places: Array[Rect2i] = [Rect2i(0, 0, 1, 1), Rect2i(1, 0, 2, 1), Rect2i(3, 0, 1, 1), Rect2i(0, 1, 1, 1)]
	FleetGrid.new(4).grow(places, [CIVILIAN, CIVILIAN, MILITARY, CIVILIAN], 0, BIG)
	var expected: Array[Rect2i] = [Rect2i(1, 1, 2, 2), Rect2i(1, 0, 2, 1), Rect2i(3, 0, 1, 1), Rect2i(0, 3, 1, 1)]
	assert_eq(places, expected)

func test_small_ships_go_behind_the_last_big_one():
	var places = _arrange([[CIVILIAN, SMALL], [MILITARY, SMALL], [SUPPORT, SMALL], [CIVILIAN, SMALL], [CIVILIAN, BIG]])
	var ships = [CIVILIAN, MILITARY, SUPPORT, CIVILIAN, CIVILIAN]
	grid.guard_rear(places, ships, 2)
	assert_eq(places[1].position.y, places[4].end.y, "the military ship first")
	assert_eq(places[2].position.y, 0, "the support ship stays")
	assert_eq(places.filter(func(place): return place.position.y >= places[4].end.y).size(), 2)
	var guarded = places.duplicate()
	grid.guard_rear(places, ships, 2)
	assert_eq(places, guarded, "enough of them: nobody moves")

## Whatever the fleet looks like: no overlap, no empty row
func test_the_rear_guard_of_any_fleet():
	var random = RandomNumberGenerator.new()
	random.seed = 3
	for run in 60:
		var ships = []
		for i in random.randi_range(1, 20):
			ships.append([random.randi_range(0, 2), BIG if random.randf() < 0.3 else SMALL])
		var places = _arrange(ships)
		grid.guard_rear(places, ships.map(func(ship): return ship[0]), 3)
		var rows = {}
		for i in places.size():
			assert_true(places[i].position.x >= 0 and places[i].end.x <= 4, "in the grid")
			for row in range(places[i].position.y, places[i].end.y):
				rows[row] = true
			for j in range(i + 1, places.size()):
				assert_false(places[i].intersects(places[j]), "run %d: %d and %d overlap" % [run, i, j])
		assert_eq(rows.size(), rows.keys().max() + 1, "run %d: no empty row" % run)

func test_without_roles_nothing_moves():
	grid = FleetGrid.new(4)
	var places: Array[Rect2i] = []
	for i in 7:
		places.append(grid.take(SMALL))
	var before = places.duplicate()
	grid.arrange(places, places.map(func(_place): return CIVILIAN))
	assert_eq(places, before)

func test_the_ships_know_their_role():
	var roles = {
		"CivilianShip": CIVILIAN, "TransportShip": CIVILIAN,
		"TurretShip": MILITARY, "DoubleTurretShip": MILITARY, "LaserShip": MILITARY, "SuperBulletShip": MILITARY, "CruiserShip": MILITARY, "CruiserShip2": MILITARY,
		"SmallShieldShip": SUPPORT, "ShieldShip": SUPPORT, "SmallHealingShip": SUPPORT, "HealingShip": SUPPORT,
		"ShieldShip2": SUPPORT, "HealingShip2": SUPPORT,
		"DoubleTurretShip2": MILITARY, "LaserShip2": MILITARY, "SuperBulletShip2": MILITARY,
		"MissileShip": MILITARY, "MissileShip2": MILITARY,
		"SmallShieldShip2": SUPPORT, "SmallHealingShip2": SUPPORT,
	}
	for ship_name in roles:
		var ship = civilian_scene(ship_name).instantiate()
		assert_eq(ship.formation_role, roles[ship_name], ship_name)
		ship.free()
