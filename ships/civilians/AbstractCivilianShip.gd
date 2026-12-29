extends AbstractShip
class_name AbstractCivilianShip

## Civilians aboard: small numbers, so that every loss shows in the count of the fleet
@export_range(0,100,1,"or_greater") var number_of_passengers = 1
@onready var construction_particles = $ConstructionParticles
@export var ship_model = ShipCatalog.ShipModels.CIVILIAN
@export var is_ship_upgradable = true

## Where the ship goes in its row of the formation: the military ones on the edges, the support ones
## (shields, healers) in the middle, the others in between (see FleetGrid.arrange)
enum FormationRole { CIVILIAN, MILITARY, SUPPORT }
@export var formation_role = FormationRole.CIVILIAN

## Speed of a ship that gets to its target, for each pixel left
const ARRIVAL_PACE = 3.0
const CRUISE_SPEED_META = "cruise_speed"
## Its turn to take a place in the formation, kept from one sector to the next (see FleetFormation).
## -1 until it has one.
var formation_rank = -1
## The cells it takes in the formation (see FleetGrid). Empty until it has some.
var formation_cells = Rect2i()

## Its collision layer once it is not stranded anymore
var _layer_in_fleet = 0

var contour_material = preload("res://shared/materials/ContourMaterial.tres")

var selected = false :
	set(new_value):
		selected = new_value
		# The hull and the flames are painted with the material of the ship
		if (selected):
			self.material = contour_material
			health_bar.pin()
		else:
			self.material = null
			health_bar.unpin()

func select():
	selected = true

func unselect():
	selected = false


## Waiting for the pilot, away from the fleet: the enemies don't see it, and neither bullets
## nor meteors hit it, until it joins the fleet
func strand():
	leave_fleet()
	add_to_group(Groups.STRANDED)
	_layer_in_fleet = collision_layer
	collision_layer = 0
	_set_shields_hittable(false)

## Part of the fleet: it counts among its civilians, and the enemies chase it
func join_fleet():
	if is_in_group(Groups.STRANDED):
		remove_from_group(Groups.STRANDED)
		collision_layer = _layer_in_fleet
		_set_shields_hittable(true)
	add_to_group(Groups.ALLY)
	add_to_group(Groups.FLOCK)

## A shield is hit on its own, apart from the hull
func _set_shields_hittable(hittable: bool):
	for child in get_children():
		if child is Shield:
			child.hittable = hittable

## Out of the fleet: lost somewhere, or already through the wormhole
func leave_fleet():
	remove_from_group(Groups.ALLY)
	remove_from_group(Groups.FLOCK)

## Not while it goes through a wormhole: it would vanish in the middle of it
func can_be_upgraded() -> bool:
	return is_ship_upgradable and is_in_play()

## Once through a wormhole, the ship waits out of play until the fleet reaches the next sector
func park_after_jump():
	leave_fleet()
	add_to_group(Groups.JUMPED)
	visible = false
	take_out_of_play()

## Full throttle, to rush through the wormhole
func boost_speed(factor: float):
	if not has_meta(CRUISE_SPEED_META):
		set_meta(CRUISE_SPEED_META, speed)
	speed = get_meta(CRUISE_SPEED_META) * factor

func reset_speed():
	if has_meta(CRUISE_SPEED_META):
		speed = get_meta(CRUISE_SPEED_META)
		remove_meta(CRUISE_SPEED_META)

## Back in play in the next sector
func unpark():
	reset_speed()
	remove_from_group(Groups.JUMPED)
	join_fleet()
	visible = true
	scale = Vector2.ONE
	put_in_play()

## In the formation or flying alone, as fast as its behavior asks. Otherwise, it slows down when it gets to its target:
## at full speed, it would go past it, turn back, and go round and round.
func _wanted_speed() -> float:
	return behavior.wanted_speed if behavior.is_in_formation() or behavior.is_flying_alone() else minf(speed, _distance_to_target() * ARRIVAL_PACE)

## From its center to the farthest point that a meteor can crash into: its hull, or its shield while it is up
func impact_radius() -> float:
	var hull: Vector2 = $CollisionShape2D.shape.get_rect().size
	var radius = maxf(hull.x, hull.y) / 2.0
	for child in get_children():
		if child is Shield and child.collision_layer != 0:
			radius = maxf(radius, child.shield_size + Shield.COLLISION_MARGIN)
	return radius

func animate_construction():
	construction_particles.emitting = true

func upgrade(ship_upgrade: ShipCatalogResourceElement):
	var parent = self.get_parent()

	var new_ship = ship_upgrade.scene.instantiate()
	new_ship.global_rotation = self.global_rotation
	new_ship.global_position = self.global_position
	new_ship.velocity = self.velocity
	# Everyone stays aboard
	new_ship.number_of_passengers = number_of_passengers
	remove_child(self.behavior)
	new_ship.set_behavior(self.behavior)

	parent.add_child(new_ship)
	# The new ship takes the old one's place in the fleet, at the same pace
	new_ship.formation_rank = formation_rank
	new_ship.formation_cells = formation_cells
	if has_meta(CRUISE_SPEED_META):
		new_ship.boost_speed(speed / get_meta(CRUISE_SPEED_META))
	
	new_ship.animate_construction()
	# Before the signal: whoever looks at the fleet must not count both
	self.queue_free()
	Events.ship_upgraded.emit(new_ship)

func _on_dead():
	super._on_dead()
	if number_of_passengers > 0:
		Effects.show_civilian_loss(global_position, number_of_passengers)
