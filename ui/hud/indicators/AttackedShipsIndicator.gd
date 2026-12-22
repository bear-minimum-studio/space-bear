extends EdgeIndicator

## Arrows around the pilot, pointing at fleet ships that are under attack outside of the screen

## How long a ship is considered under attack after being hurt
const ATTACK_DISPLAY_DURATION = 2.0
const MOTHERSHIP_SCALE = 1.5
## Ships in the same direction share one arrow, bigger when there are more of them
const SCALE_PER_EXTRA_SHIP = 0.15
const MAX_GROUP_SCALE = 1.6
const BLINK_SPEED = 8.0

## ship -> remaining time under attack
var _attacked_ships = {}

func _ready():
	Events.ship_hurt.connect(_on_ship_hurt)

func _on_ship_hurt(ship: Node2D):
	if ship.is_in_group(Groups.FLOCK):
		_attacked_ships[ship] = ATTACK_DISPLAY_DURATION

func _process(delta):
	super(delta)
	for ship in _attacked_ships.keys():
		_attacked_ships[ship] -= delta
		if _attacked_ships[ship] <= 0 or not is_instance_valid(ship):
			_attacked_ships.erase(ship)

func _draw():
	var screen = Rect2(Vector2.ZERO, size)
	var center = _ring_center()
	# Blink between full and half opacity
	var alpha = 0.75 + 0.25 * sin(_time * BLINK_SPEED)

	# bucket index -> number of attacked ships in that direction
	var groups = {}
	for ship in _attacked_ships:
		var ship_position = ship.get_global_transform_with_canvas().origin
		if screen.has_point(ship_position):
			continue

		var direction = (ship_position - center).normalized()
		if ship is MotherShip:
			# The mothership always gets its own, bigger arrow
			_draw_arrow(_ring_tip(center, direction), direction, MOTHERSHIP_SCALE, alpha)
			continue
		var bucket = _direction_bucket(direction)
		groups[bucket] = groups.get(bucket, 0) + 1

	for bucket in groups:
		var direction = _bucket_direction(bucket)
		var group_scale = min(1.0 + SCALE_PER_EXTRA_SHIP * (groups[bucket] - 1), MAX_GROUP_SCALE)
		_draw_arrow(_ring_tip(center, direction), direction, group_scale, alpha)
