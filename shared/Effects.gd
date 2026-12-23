class_name Effects

## Short-lived things that show up in the current sector and go away on their own

const EXPLOSION_SCENE = preload("res://shared/explosion/Explosion.tscn")
const BONUS_RESOURCES_SCENE = preload("res://shared/popups/BonusResources.tscn")
const BONUS_FUEL_SCENE = preload("res://shared/popups/BonusFuel.tscn")
const CIVILIAN_BONUS_SCENE = preload("res://shared/popups/CivilianBonus.tscn")
const CIVILIAN_MALUS_SCENE = preload("res://shared/popups/CivilianMalus.tscn")

## A ship blows up. The explosion plays even if the game is paused: useful for the game over screen,
## but it also plays while the player upgrades a ship.
static func explode(at: Vector2, explosion_scale: float):
	var explosion = EXPLOSION_SCENE.instantiate()
	explosion.scale = explosion_scale * Vector2.ONE
	explosion.process_mode = Node.PROCESS_MODE_ALWAYS
	_add_to_world(explosion, at)

## "+5" in ore, floating where it was earned
static func show_ore_gain(at: Vector2, amount: int):
	_show_popup(BONUS_RESOURCES_SCENE, at, amount)

## "+1" in fuel, floating where it was taken
static func show_fuel_gain(at: Vector2, amount: int):
	_show_popup(BONUS_FUEL_SCENE, at, amount)

## "-1" civilian, floating where they died
static func show_civilian_loss(at: Vector2, amount: int):
	_show_popup(CIVILIAN_MALUS_SCENE, at, amount)

## "+1" civilian, floating where the ship joined the fleet
static func show_civilian_rescue(at: Vector2, amount: int):
	_show_popup(CIVILIAN_BONUS_SCENE, at, amount)

static func _show_popup(scene: PackedScene, at: Vector2, amount: int):
	var popup = scene.instantiate()
	popup.init(amount)
	_add_to_world(popup, at)

static func _add_to_world(effect: Node2D, at: Vector2):
	# Placed before it enters the tree: an explosion shakes the camera from where it is right away
	effect.global_position = at
	WorldReference.current_world.add_child(effect)
