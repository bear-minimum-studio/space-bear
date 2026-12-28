extends Resource
class_name SectorEvent

## Something that happens once the fleet has gone far enough in the sector, or once an objective step shows up:
## a message from the commander, enemies showing up, drifting asteroids, or any of them

enum Direction { AHEAD, BEHIND, LEFT, RIGHT }

## Fleet progress toward the wormhole that triggers the event, from 0 to 1
@export_range(0.0, 1.0, 0.01) var at_progress = 0.5
## Triggered by an objective step showing up instead, counted from 0. -1: by the fleet's progress
@export var after_step = -1
## Seconds between the step showing up and the event
@export var delay = 0.0
## Said in a bubble while the game goes on: keep it short
@export var message = ""
@export var enemies: Array[PackedScene] = []
## Where the enemies come from, relative to the fleet's heading
@export var direction: Direction = Direction.AHEAD
## How far from the mothership the enemies show up: far enough to be off screen
@export var distance = 1300.0
## Space between the enemies, side by side
@export var spacing = 140.0
## How far each enemy may be from its place in the line, at random, so that a horde looks like one
@export var scatter = 0.0
## The enemies jump in through small wormholes instead of flying in from afar.
## Keep the distance short, so that the player sees them come out.
@export var warp_in = false

@export_group("Drifting asteroids")
## Asteroids full of ore drifting toward the fleet's route, from the event's direction.
## They are aimed at where the fleet will be when they get there.
@export_range(0, 20) var drifting_asteroids = 0
@export var asteroid_speed = 130.0
## How spread out the drifting asteroids are, along the fleet's route
@export var asteroid_spread = 500.0
## Size of the rocks: small ones make a rain, with less ore and lighter impacts
@export_range(0.2, 1.5, 0.05) var asteroid_scale = 1.0
## Ore in each of them. 0: as much as their size gives
@export_range(0, 20) var asteroid_ore = 0
## Where along the convoy the asteroids are aimed, from its head (0) to its tail (1):
## the middle rather than the head, where the turret ships of the rearguard can help
@export_range(0.0, 1.0, 0.05) var asteroid_aim_along_fleet = 0.75
## How far from the route the asteroids start, instead of the event's distance:
## far enough to leave time to intercept them
@export var asteroid_distance = 2800.0
