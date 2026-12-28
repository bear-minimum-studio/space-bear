extends Resource
class_name EnemyOption

## A kind of enemy the generator can buy with the threat of a sector (see SectorGenerator)

@export var scene: PackedScene
## What it costs: 1 is a base enemy
@export_range(0.1, 10.0, 0.1, "or_greater") var threat = 1.0
## How often it is picked, compared to the others of the recipe
@export_range(0.0, 10.0, 0.1) var weight = 1.0
## Never before that difficulty
@export_range(1, 10) var min_difficulty = 1
## It only supports the others (shield, repairs): never alone, at least two enemies that fight for each one
@export var support = false
