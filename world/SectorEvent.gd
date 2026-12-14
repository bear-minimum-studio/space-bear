extends Resource
class_name SectorEvent

## Something that happens once the fleet has gone far enough in the sector:
## a message from the commander, enemies showing up, or both

enum Direction { AHEAD, BEHIND, LEFT, RIGHT }

## Fleet progress toward the wormhole that triggers the event, from 0 to 1
@export_range(0.0, 1.0, 0.01) var at_progress = 0.5
@export_multiline var message = ""
@export var enemies: Array[PackedScene] = []
## Where the enemies come from, relative to the fleet's heading
@export var direction: Direction = Direction.AHEAD
## How far from the mothership the enemies show up: far enough to be off screen
@export var distance = 1300.0
## Space between the enemies, side by side
@export var spacing = 140.0
