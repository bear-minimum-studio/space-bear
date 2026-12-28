extends Resource
class_name SectorRecipe

## A kind of sector: what the generator may put in it, and how much (see SectorGenerator).
## Ranges are drawn at random between x and y, both included.
## To add a kind of sector: a new recipe in world/generator/recipes/, added to GeneratedWorld.tscn.

@export var title = ""
## Shown as the objective of the sector
@export var mission = ""
## Said by the commander on arrival: one of them, at random
@export_multiline var intros: Array[String] = []
## Colors of the background: one of them, at random
@export var tints: Array[Color] = [Color.WHITE]
## From the mothership to the wormhole. The fleet covers 45 a second (the speed of AbstractCivilianShip.tscn).
@export var route_length = Vector2i(2100, 2700)

@export_group("Threat")
## Multiplies the threat that the difficulty gives
@export_range(0.0, 3.0, 0.05) var threat = 1.0
@export var enemies: Array[EnemyOption] = []
## How the threat is shared between the enemies already out there, that come to the fleet from the start,
## the waves on the way, and the attack during the evacuation. Only their proportions matter.
@export_range(0.0, 10.0, 0.1) var patrols_share = 1.0
@export_range(0.0, 10.0, 0.1) var waves_share = 1.0
@export_range(0.0, 10.0, 0.1) var evacuation_share = 1.0
@export var waves = Vector2i(1, 2)
## How often a wave jumps in right next to the fleet instead of flying in from afar
@export_range(0.0, 1.0, 0.05) var warp_in_chance = 0.0

@export_group("Rocks")
## Groups of asteroids to mine, and how many asteroids in each
@export var asteroid_fields = Vector2i(0, 1)
@export var asteroids_per_field = Vector2i(2, 4)
## How far from the route the fields are: the further, the longer the pilot leaves the fleet alone
@export var field_distance = Vector2i(200, 700)
@export var meteor_showers = Vector2i.ZERO
@export var meteors_per_shower = Vector2i(8, 12)

@export_group("Stranded ships")
## Ships to bring back before the fleet sets off
@export var stranded_ships = Vector2i.ZERO
## Which ones: picked at random, put one several times to see it more often
@export var stranded_scenes: Array[PackedScene] = []
@export var stranded_distance = Vector2i(900, 1500)

@export_group("Castaways")
## How often there are ships off the route, that the fleet doesn't wait for. Each time, a dialogue introduces them:
## keep it rare. Not with stranded ships: that sector is already about a rescue.
@export_range(0.0, 1.0, 0.05) var castaways_chance = 0.35
@export var castaway_ships = Vector2i(2, 4)
## Which ones: picked at random, put one several times to see it more often
@export var castaway_scenes: Array[PackedScene] = [
	preload("res://ships/civilians/civilian-ship/CivilianShip.tscn"),
	preload("res://ships/civilians/civilian-ship/CivilianShip.tscn"),
	preload("res://ships/civilians/civilian-ship/CivilianShip.tscn"),
	preload("res://ships/civilians/transport-ship/TransportShip.tscn"),
]
## What they are doing there, with their dialogues: a scene of Castaways without ships, one of them at random
@export var castaway_groups: Array[PackedScene] = [
	preload("res://world/castaways/PlanetCastaways.tscn"),
	preload("res://world/castaways/DriftingCastaways.tscn"),
]
## How far from the route they are
@export var castaway_distance = Vector2i(1100, 1500)
