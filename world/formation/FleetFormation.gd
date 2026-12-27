extends Resource
class_name FleetFormation

## How the fleet lines up behind the mothership: rows of a few ships, big ones taking more room,
## slightly staggered so that it doesn't look like a parade.
## The only place that decides where the ships go: the regroup, the ready-made fleets
## (see Game.start_fleet) and the arrival in every sector use it. To change the formation, edit
## FleetFormation.tres in the inspector, or give a sector its own (see AbstractWorld.fleet_formation).
## Within its row, the role of a ship decides its place (see FleetGrid.arrange), never how far behind it is:
## that is up to the player, who picks which ship to upgrade. The only exception is the rear guard:
## a few small ships go behind the last big one (see FleetGrid.guard_rear).
## For a whole other shape, override offset_of in a script that extends this one.

## Ships per row, when they are all small
@export_range(1, 12) var columns = 4
## Size of a place in a row, across and along the route. A ship takes as many as its size needs.
@export_range(40.0, 200.0, 1.0, "or_greater") var cell_size = 74.0
## From the mothership's center to the front of the first row
@export_range(0.0, 500.0, 5.0, "or_greater") var start_distance = 150.0
## How much further apart the rows and the ships of a row are while no enemy is near (see FleetAlert).
## 1: as close as in an attack
@export_range(1.0, 3.0, 0.05) var loose_spacing = 1.6
## Small ships, civilian or military, that stay behind the last transport to protect it. 0: no rear guard
@export_range(0, 8) var rear_guard = 3
## Each ship is moved off its place by up to that much, in cells: x across, y along the route.
## A given place is always moved the same way, so that the formation is the same in every sector.
@export var jitter = Vector2(0.12, 0.3)

## Part of a sprite that is the ship itself, not empty margin
const SPRITE_FILL = 0.8

## The places of an empty formation
func new_grid() -> FleetGrid:
	return FleetGrid.new(columns)

## Puts the whole fleet in formation behind its mothership, facing that way and stopped, in loose formation.
## The ships keep their order from the last time, the new ones go last. The gaps left by the lost ships are filled.
## Works before the fleet enters the tree.
func line_up(flock: Node2D, heading: Vector2):
	var mother_ship: MotherShip = flock.get_node("MotherShip")
	_face(mother_ship, heading)
	_give_places(flock)
	for ship in _in_order(flock):
		ship.position = mother_ship.position + place_of(ship, heading, true)
		_face(ship, heading)

## The ship was upgraded: it swaps with a ship of its row if its new role asks for it.
## If it grew, the ships around and behind make room for it.
## Only gives the places: the ships still have to fly there (see place_of).
func adapt_to_upgrade(ship: AbstractCivilianShip, flock: Node2D):
	var grid = new_grid()
	var ships = _in_order(flock)
	var places = _places_of(ships)
	var size = grid.fit(cells_for(ship))
	if size == ship.formation_cells.size:
		grid.settle(places, _roles_of(ships), ships.find(ship))
	else:
		grid.grow(places, _roles_of(ships), ships.find(ship), size)
	grid.guard_rear(places, _roles_of(ships), rear_guard)
	_set_places(ships, places)

## Gives the ship that joins later the next free place, whatever its role.
## Behind the last transport, a few others may have to go and guard it: their places change too,
## unless `guarded` is false. The guard is then back in the next sector (see line_up).
func add_ship(ship: AbstractCivilianShip, flock: Node2D, guarded := true):
	var others = _in_order(flock).filter(func(other): return other != ship and has_place(other))
	var grid = new_grid()
	for place in _places_of(others):
		grid.occupy(place)
	ship.formation_rank = 0 if others.is_empty() else others[-1].formation_rank + 1
	ship.formation_cells = grid.take(cells_for(ship))
	if not guarded:
		return
	var ships = others + [ship]
	var places = _places_of(ships)
	grid.guard_rear(places, _roles_of(ships), rear_guard)
	_set_places(ships, places)

func has_place(ship: AbstractCivilianShip) -> bool:
	return ship.formation_cells.has_area()

## The place of the ship, from the mothership, the fleet heading that way
func place_of(ship: AbstractCivilianShip, heading: Vector2, loose: bool) -> Vector2:
	return offset_of(ship.formation_cells, heading, loose_spacing if loose else 1.0)

## From front to back in their order, then each in its row according to its role
func _give_places(flock: Node2D):
	var grid = new_grid()
	var ships = _in_order(flock)
	var places: Array[Rect2i] = []
	for i in ships.size():
		ships[i].formation_rank = i
		places.append(grid.take(cells_for(ships[i])))
	grid.arrange(places, _roles_of(ships))
	grid.guard_rear(places, _roles_of(ships), rear_guard)
	_set_places(ships, places)

func _places_of(ships: Array) -> Array[Rect2i]:
	var places: Array[Rect2i] = []
	places.assign(ships.map(func(ship): return ship.formation_cells))
	return places

func _roles_of(ships: Array) -> Array:
	return ships.map(func(ship): return ship.formation_role)

func _set_places(ships: Array, places: Array[Rect2i]):
	for i in ships.size():
		ships[i].formation_cells = places[i]

## How many places the ship takes: across, then along the route
func cells_for(ship: AbstractCivilianShip) -> Vector2i:
	var sprite: Sprite2D = ship.ship
	if sprite.texture == null:
		return Vector2i.ONE
	var size = sprite.texture.get_size() * sprite.scale.abs() * SPRITE_FILL
	# Ships face right: their length is along x
	return Vector2i(maxi(ceili(size.y / cell_size), 1), maxi(ceili(size.x / cell_size), 1))

## From the mothership to the middle of those cells, slightly off, the fleet heading that way
func offset_of(cells: Rect2i, heading: Vector2, spacing: float) -> Vector2:
	var random = RandomNumberGenerator.new()
	random.seed = hash(cells)
	var center = Vector2(cells.position) + Vector2(cells.size) / 2.0
	var across = (center.x - columns / 2.0 + random.randf_range(-jitter.x, jitter.x)) * cell_size * spacing
	var behind = start_distance + (center.y + random.randf_range(-jitter.y, jitter.y)) * cell_size * spacing
	return -heading * behind + heading.orthogonal() * across

## The ships behind the mothership, by rank. The ones without a rank yet go last, in the order of the scene.
func _in_order(flock: Node2D) -> Array:
	var ships = flock.get_children().filter(func(ship):
		return ship is AbstractCivilianShip and not ship is MotherShip and not ship.is_queued_for_deletion())
	var ranked = ships.filter(func(ship): return ship.formation_rank >= 0)
	ranked.sort_custom(func(a, b): return a.formation_rank < b.formation_rank)
	return ranked + ships.filter(func(ship): return ship.formation_rank < 0)

func _face(ship: AbstractCivilianShip, heading: Vector2):
	ship.rotation = heading.angle()
	ship.rotation_target = ship.rotation
	ship.velocity = Vector2.ZERO
