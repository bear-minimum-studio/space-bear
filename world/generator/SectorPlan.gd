extends RefCounted
class_name SectorPlan

## What a generated sector is made of, before it is built: only data, so that a sector can be known
## (to choose a route, for instance) without loading it. Made by SectorGenerator.plan().
## The positions are relative to the mothership's start.

var recipe: SectorRecipe
var difficulty = 1
## The same recipe, difficulty and seed always give the same plan
var sector_seed = 0

var route = Vector2.ZERO
var intro = ""
var tint = Color.WHITE
## See SectorBackground.place
var background_place = Vector2.ZERO
var asteroids: Array[Vector2] = []
## Enemies there from the start: {option: EnemyOption, position}
var patrols: Array[Dictionary] = []
## Waves and meteor showers, by progress of the fleet
var events: Array[SectorEvent] = []
## Null if nobody attacks then
var evacuation_wave: SectorEvent
## {scene, position, rotation}
var stranded: Array[Dictionary] = []
## The scene of the ships to save off the route, null if there are none, and where it is
var castaway_group: PackedScene
var castaways_place = Vector2.ZERO
## {scene, position, rotation}, around that place
var castaways: Array[Dictionary] = []
## Threat of every enemy of the sector, together
var threat = 0.0

func enemy_count() -> int:
	var count = patrols.size() + (evacuation_wave.enemies.size() if evacuation_wave != null else 0)
	for event in events:
		count += event.enemies.size()
	return count

func meteor_count() -> int:
	return events.reduce(func(total, event): return total + event.drifting_asteroids, 0)

func _to_string() -> String:
	return "%s, difficulty %d, seed %d: threat %.0f, %d enemies, %d asteroids, %d meteors, %d stranded ships, %d castaways" % [
		recipe.title, difficulty, sector_seed, threat, enemy_count(), asteroids.size(), meteor_count(), stranded.size(), castaways.size()]
