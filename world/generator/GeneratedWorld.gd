extends AbstractWorld
class_name GeneratedWorld

## A sector made at random each time it is instantiated. It is a scene like the other sectors:
## put one that inherits GeneratedWorld.tscn, with its difficulty, in Game.worlds.

@export_group("Generator")
## The kinds of sectors it can be: one is picked at random
@export var recipes: Array[SectorRecipe] = []
## 0: nothing is generated, for the scene that the others inherit
@export_range(0, 10) var difficulty = 0
## The same seed always gives the same sector. 0: another one each time
@export var sector_seed = 0

## What was generated
var plan: SectorPlan
## So that two sectors in a row are not of the same kind
static var _last_recipe: SectorRecipe

## The sector of that plan
static func from_plan(from: SectorPlan) -> GeneratedWorld:
	var world: GeneratedWorld = load("res://world/generator/GeneratedWorld.tscn").instantiate()
	world._build(from)
	return world

## Before anything uses the sector: the fleet lines up toward its wormhole before it enters the tree
func _notification(what: int):
	if what == NOTIFICATION_SCENE_INSTANTIATED and difficulty > 0 and not recipes.is_empty():
		_generate()

func _generate():
	var used_seed = sector_seed if sector_seed != 0 else randi()
	var random = RandomNumberGenerator.new()
	random.seed = used_seed
	var choices = recipes
	if sector_seed == 0 and recipes.size() > 1:
		choices = recipes.filter(func(recipe): return recipe != _last_recipe)
	var recipe = choices[random.randi_range(0, choices.size() - 1)]
	_last_recipe = recipe
	_build(SectorGenerator.plan(recipe, difficulty, used_seed))

func _build(from: SectorPlan):
	plan = from
	SectorGenerator.build(plan, self)
	print("Generated sector: ", plan)
