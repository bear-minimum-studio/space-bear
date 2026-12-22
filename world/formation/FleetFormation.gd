extends Resource
class_name FleetFormation

## How the fleet lines up behind the mothership: rows of a few ships, big ones taking more room,
## slightly staggered so that it doesn't look like a parade.
## The only place that decides where the ships go: the regroup, the ready-made fleets
## (see Game.start_fleet) and the arrival in every sector use it. To change the formation, edit
## FleetFormation.tres in the inspector, or give a sector its own (see AbstractWorld.fleet_formation).
## Within its row, the role of a ship decides its place (see FleetGrid.arrange), never how far behind it is:
## that is up to the player, who picks which ship to upgrade.
## For a whole other shape, override offset_of in a script that extends this one.

## Ships per row, when they are all small
@export_range(1, 12) var columns = 4
## Size of a place in a row, across and along the route. A ship takes as many as its size needs.
@export_range(40.0, 200.0, 1.0, "or_greater") var cell_size = 74.0
## From the mothership's center to the front of the first row
@export_range(0.0, 500.0, 5.0, "or_greater") var start_distance = 150.0
## Each ship is moved off its place by up to that much, in cells: x across, y along the route.
## A given place is always moved the same way, so that the formation is the same in every sector.
@export var jitter = Vector2(0.12, 0.3)

## Part of a sprite that is the ship itself, not empty margin
const SPRITE_FILL = 0.8

## The places of an empty formation
func new_grid() -> FleetGrid:
	return FleetGrid.new(columns)

## Puts the whole fleet in formation behind its mothership, facing that way and stopped.
## The ships keep their order from the last time, the new ones go last. The gaps left by the lost ships are filled.
## Works before the fleet enters the tree. Returns the grid, for the ships that join later.
func line_up(flock: Node2D, heading: Vector2) -> FleetGrid:
	var mother_ship: MotherShip = flock.get_node("MotherShip")
	_face(mother_ship, heading)
	var grid = new_grid()
	var ships = _in_order(flock)
	var places: Array[Rect2i] = []
	for ship in ships:
		ship.formation_rank = grid.ship_count
		places.append(grid.take(cells_for(ship)))
	grid.arrange(places, ships.map(func(ship): return ship.formation_role))
	for i in ships.size():
		ships[i].position = mother_ship.position + offset_of(places[i], heading)
		_face(ships[i], heading)
	return grid

## Gives the ship that joins later the next free place, whatever its role, and returns it, from the mothership
func take_place(ship: AbstractCivilianShip, grid: FleetGrid, heading: Vector2) -> Vector2:
	ship.formation_rank = grid.ship_count
	return offset_of(grid.take(cells_for(ship)), heading)

## How many places the ship takes: across, then along the route
func cells_for(ship: AbstractCivilianShip) -> Vector2i:
	var sprite: Sprite2D = ship.ship
	if sprite.texture == null:
		return Vector2i.ONE
	var size = sprite.texture.get_size() * sprite.scale.abs() * SPRITE_FILL
	# Ships face right: their length is along x
	return Vector2i(maxi(ceili(size.y / cell_size), 1), maxi(ceili(size.x / cell_size), 1))

## From the mothership to the middle of those cells, slightly off, the fleet heading that way
func offset_of(cells: Rect2i, heading: Vector2) -> Vector2:
	var random = RandomNumberGenerator.new()
	random.seed = hash(cells)
	var center = Vector2(cells.position) + Vector2(cells.size) / 2.0
	var across = (center.x - columns / 2.0 + random.randf_range(-jitter.x, jitter.x)) * cell_size
	var behind = start_distance + (center.y + random.randf_range(-jitter.y, jitter.y)) * cell_size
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
