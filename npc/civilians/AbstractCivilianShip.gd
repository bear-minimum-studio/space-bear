extends "res://npc/AbstractShip.gd"
class_name AbstractCivilianShip

@export_range(0,10000,1,"or_greater") var number_of_passengers = 10;
@onready var construction_particles = $ConstructionParticles
@export var ship_model = ShipCatalog.ShipModels.CIVILIAN
@export var is_ship_upgradable = true

const CRUISE_SPEED_META = "cruise_speed"
## Place in the fleet relative to the mothership, kept from one sector to the next
const FORMATION_OFFSET_META = "formation_offset"

var contour_material = preload("res://materials/ContourMaterial.tres")
var civilian_malus_scene = preload("res://fx/popups/CivilianMalus.tscn")

var selected = false :
	set(new_value):
		selected = new_value
		if (selected):
			self.material = contour_material
			self.health_bar.force_visibility(true)
		else:
			self.material = null
			self.health_bar.force_visibility(false)
		# The contour is on the ship itself, for its hull and its flames. The hull of the specialists
		# has its own material, the livery of their role: it gets a contour that keeps its colors
		if livery != null:
			$Ship.material = _contour_over_livery() if selected else livery

## The material of the hull, for the ships that have their own colors
@onready var livery: ShaderMaterial = $Ship.material

func _contour_over_livery() -> ShaderMaterial:
	var contour = contour_material.duplicate()
	contour.set_shader_parameter("use_ramp", livery.get_shader_parameter("use_ramp"))
	contour.set_shader_parameter("ramp", livery.get_shader_parameter("ramp"))
	return contour

func select():
	selected = true

func unselect():
	selected = false


## Going into a wormhole: no more control, no damage, no health bar
func enter_wormhole():
	process_mode = Node.PROCESS_MODE_DISABLED
	$HealthSystem.invulnerable = true
	$UI.visible = false

## Not while it goes through a wormhole: it would vanish in the middle of it
func can_be_upgraded() -> bool:
	return is_ship_upgradable and process_mode != Node.PROCESS_MODE_DISABLED

## Once through a wormhole, the ship waits out of play until the fleet reaches the next sector
func park_after_jump():
	remove_from_group("ally")
	remove_from_group("flock")
	add_to_group("jumped")
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED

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
	remove_from_group("jumped")
	add_to_group("ally")
	add_to_group("flock")
	visible = true
	scale = Vector2.ONE
	process_mode = Node.PROCESS_MODE_INHERIT
	$HealthSystem.invulnerable = false
	$UI.visible = true

func set_convoy_path(target_position: Vector2, mothership_position: Vector2):
	# all allies should aim to reach the wormhole while keeping their relative position
	# the allies behind the mothership have a longer way to go
	var mothership_trajectory = target_position - mothership_position
	var direction = mothership_trajectory / mothership_trajectory.length()
	var additional_trajectory = (mothership_position - self.global_position).project(direction)
	var trajectory = mothership_trajectory + additional_trajectory
	behavior.target_position = self.global_position + trajectory

func animate_construction():
	construction_particles.emitting = true

func upgrade(ship_upgrade: ShipCatalogResourceElement):
	var parent = self.get_parent()

	var new_ship = ship_upgrade.scene.instantiate()
	new_ship.global_rotation = self.global_rotation
	new_ship.global_position = self.global_position
	new_ship.velocity = self.velocity
	remove_child(self.behavior)
	new_ship.set_behavior(self.behavior)

	parent.add_child(new_ship)
	# The new ship takes the old one's place in the fleet, at the same pace
	if has_meta(FORMATION_OFFSET_META):
		new_ship.set_meta(FORMATION_OFFSET_META, get_meta(FORMATION_OFFSET_META))
	if has_meta(CRUISE_SPEED_META):
		new_ship.boost_speed(speed / get_meta(CRUISE_SPEED_META))
	
	new_ship.animate_construction()
	Events.ship_upgraded.emit(new_ship)

	self.queue_free()

func _on_dead():
	super._on_dead()
	
	var civilian_malus = civilian_malus_scene.instantiate()
	civilian_malus.init(number_of_passengers)
	civilian_malus.global_position = self.global_position
	WorldReference.current_world.add_child(civilian_malus)
