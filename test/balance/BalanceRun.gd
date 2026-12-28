extends Node

## Plays the whole campaign with a bot, to measure the game's balance.
## The bot flies the pilot (rescues the stranded ships, shoots the enemies, then the rocks
## drifting toward the fleet, then mines) and spends the ore with an upgrade strategy.
## One line per sector is printed, starting with "BALANCE ", in JSON.
##
## Fast, without a window (one frame = 1/60 s of game time, as fast as the CPU goes):
##   godot --headless --fixed-fps 60 --path . res://test/TestBalance.tscn -- strategy=balanced seed=1
## To watch it play: godot --path . res://test/TestBalance.tscn -- strategy=balanced
## Arguments after "--", all optional:
##   strategy=balanced   how the ore is spent (see STRATEGIES)
##   seed=1        random seed, for the waves' and rocks' spread
##   price=1.0     multiplies every upgrade's price
##   ore=1.0       multiplies the ore given by enemies and asteroids
##   enemy_hp=1.0  multiplies the enemies' health
##   enemy_dps=1.0 multiplies how fast the enemies shoot
##   aim=0.08      the pilot's aim error, in radians (0 is perfect)
##   game=res://test/TestRandomCampaign.tscn   another scene that inherits the game: a preset, the random campaign...
##   recipe=Ambush difficulty=3   with a preset as the game: plays only that generated sector (see world/generator/)
##   mothership=rampart|artillery|both   also buys these upgrades of the mothership, every level
##   verbose=1     prints what is going on every 10 s
## Balance runs are driven and compared to targets by test/balance/balance.py.

## Upgrade strategies: rules tried in order, [from, to, how many ships of the "to" kind at most,
## counted with what they became]. The first rule that applies is bought as soon as there is
## the ore for it; until then, nothing else is bought (the bot saves up).
## "share" in place of a count: at most that share of the upgradable ships.
const M = ShipCatalog.ShipModels
const STRATEGIES = {
	# Only the upgrade the second sector asks for, after the one that the ore of the first sector allows
	"minimal": [[M.CIVILIAN, M.SMALL_TURRET, 5]],
	"turrets": [
		[M.CIVILIAN, M.SMALL_TURRET, 4],
		[M.SMALL_TURRET, M.DOUBLE_TURRET, 2],
		[M.CIVILIAN, M.SMALL_TURRET, 8],
		[M.TRANSPORT, M.CRUISER, 1],
		[M.SMALL_TURRET, M.SUPER_BULLET_TURRET, 3],
		[M.SMALL_TURRET, M.LASER_TURRET, 3],
		[M.TRANSPORT, M.CRUISER, 100],
		[M.CIVILIAN, M.SMALL_TURRET, 100],
		[M.SMALL_TURRET, M.DOUBLE_TURRET, 100],
		[M.CRUISER, M.CRUISER_2, 100],
		[M.DOUBLE_TURRET, M.DOUBLE_TURRET_2, 100],
		[M.LASER_TURRET, M.LASER_TURRET_2, 100],
		[M.SUPER_BULLET_TURRET, M.SUPER_BULLET_TURRET_2, 100],
	],
	"balanced": [
		[M.CIVILIAN, M.SMALL_TURRET, 3],
		[M.CIVILIAN, M.SMALL_HEAL, 1],
		[M.SMALL_TURRET, M.DOUBLE_TURRET, 2],
		[M.CIVILIAN, M.SMALL_SHIELD, 2],
		[M.CIVILIAN, M.SMALL_TURRET, 6],
		[M.SMALL_TURRET, M.LASER_TURRET, 2],
		[M.TRANSPORT, M.HEAL, 1],
		[M.SMALL_TURRET, M.SUPER_BULLET_TURRET, 2],
		[M.TRANSPORT, M.SHIELD, 1],
		[M.SMALL_TURRET, M.MISSILE, 1],
		[M.TRANSPORT, M.CRUISER, 1],
		[M.CIVILIAN, M.SMALL_HEAL, 3],
		[M.CIVILIAN, M.SMALL_TURRET, 100],
		[M.TRANSPORT, M.SHIELD, 2],
		[M.TRANSPORT, M.CRUISER, 100],
		[M.SHIELD, M.SHIELD_2, 1],
		[M.SMALL_TURRET, M.DOUBLE_TURRET, 100],
		[M.CRUISER, M.CRUISER_2, 100],
		[M.HEAL, M.HEAL_2, 100],
		[M.SHIELD, M.SHIELD_2, 100],
		[M.SMALL_SHIELD, M.SMALL_SHIELD_2, 100],
		[M.SMALL_HEAL, M.SMALL_HEAL_2, 100],
		[M.DOUBLE_TURRET, M.DOUBLE_TURRET_2, 100],
		[M.LASER_TURRET, M.LASER_TURRET_2, 100],
		[M.SUPER_BULLET_TURRET, M.SUPER_BULLET_TURRET_2, 100],
	],
	# Mostly shields and healers, with just enough guns to protect them: the fleet starts with 3 turret ships
	"support": [
		[M.CIVILIAN, M.SMALL_SHIELD, 2],
		[M.CIVILIAN, M.SMALL_HEAL, 1],
		[M.CIVILIAN, M.SMALL_TURRET, 5],
		[M.SMALL_TURRET, M.DOUBLE_TURRET, 2],
		[M.TRANSPORT, M.SHIELD, 1],
		[M.CIVILIAN, M.SMALL_HEAL, 2],
		[M.TRANSPORT, M.HEAL, 1],
		[M.CIVILIAN, M.SMALL_TURRET, 7],
		[M.SMALL_TURRET, M.LASER_TURRET, 2],
		[M.TRANSPORT, M.SHIELD, 2],
		[M.TRANSPORT, M.HEAL, 100],
		[M.CIVILIAN, M.SMALL_SHIELD, 100],
		[M.CIVILIAN, M.SMALL_HEAL, 100],
		[M.SHIELD, M.SHIELD_2, 100],
		[M.HEAL, M.HEAL_2, 100],
		[M.SMALL_SHIELD, M.SMALL_SHIELD_2, 100],
		[M.SMALL_HEAL, M.SMALL_HEAL_2, 100],
	],
	# All the ore in one kind of ship, with a healer for the pilot: none of them must beat a mixed fleet
	"shields": [
		[M.CIVILIAN, M.SMALL_HEAL, 1],
		[M.TRANSPORT, M.SHIELD, 100],
		[M.CIVILIAN, M.SMALL_SHIELD, 100],
		[M.SHIELD, M.SHIELD_2, 100],
		[M.SMALL_SHIELD, M.SMALL_SHIELD_2, 100],
	],
	"healers": [
		[M.CIVILIAN, M.SMALL_HEAL, 4],
		[M.TRANSPORT, M.HEAL, 100],
		[M.CIVILIAN, M.SMALL_HEAL, 100],
		[M.HEAL, M.HEAL_2, 100],
		[M.SMALL_HEAL, M.SMALL_HEAL_2, 100],
	],
	"black_bears": [
		[M.CIVILIAN, M.SMALL_HEAL, 1],
		[M.SMALL_TURRET, M.DOUBLE_TURRET, 100],
		[M.CIVILIAN, M.SMALL_TURRET, 100],
		[M.DOUBLE_TURRET, M.DOUBLE_TURRET_2, 100],
	],
	"lasers": [
		[M.CIVILIAN, M.SMALL_HEAL, 1],
		[M.SMALL_TURRET, M.LASER_TURRET, 100],
		[M.CIVILIAN, M.SMALL_TURRET, 100],
		[M.LASER_TURRET, M.LASER_TURRET_2, 100],
	],
	"kodiaks": [
		[M.CIVILIAN, M.SMALL_HEAL, 1],
		[M.SMALL_TURRET, M.SUPER_BULLET_TURRET, 100],
		[M.CIVILIAN, M.SMALL_TURRET, 100],
		[M.SUPER_BULLET_TURRET, M.SUPER_BULLET_TURRET_2, 100],
	],
	"sun_bears": [
		# Sector 2 asks for an upgrade, and does not give enough ore for a launcher
		[M.CIVILIAN, M.SMALL_TURRET, 4],
		[M.CIVILIAN, M.SMALL_HEAL, 1],
		[M.SMALL_TURRET, M.MISSILE, 100],
		[M.CIVILIAN, M.SMALL_TURRET, 100],
		[M.MISSILE, M.MISSILE_2, 100],
	],
	"grizzlies": [
		[M.CIVILIAN, M.SMALL_HEAL, 1],
		[M.TRANSPORT, M.CRUISER, 100],
		[M.CRUISER, M.CRUISER_2, 100],
		[M.CIVILIAN, M.SMALL_TURRET, 100],
	],
	# The mothership first: use it with mothership=both
	"mothership": [[M.CIVILIAN, M.SMALL_TURRET, 4]],
}

## The pilot flies at the player ship's top speed, turns at this rate
const PILOT_TURN_RATE = 5.0
## Shoots when aligned this much with its aim and that close
const FIRE_ANGLE = 0.15
const FIRE_DISTANCE = 650.0
## Keeps that far from what it shoots: out of most enemies' range
const STANDOFF = 400.0
## Under that much health, the pilot goes back to the fleet to be healed, until it has that much
const RETREAT_HEALTH = 0.35
const BACK_IN_FIGHT_HEALTH = 0.75
## Enemies this close to the fleet, or to the pilot, are worth chasing
const THREAT_RANGE = 1300.0
const PILOT_THREAT_RANGE = 700.0
## Rocks to mine, at most that far from the mothership
const MINING_RANGE = 2500.0
## Where the pilot waits when there is nothing to do, from the mothership
const ESCORT_OFFSET = Vector2(250, -200)
## How often the bot tries to buy an upgrade
const SHOPPING_PERIOD = 1.0
## A sector taking longer than this, in seconds, is stuck: the run stops
const SECTOR_TIMEOUT = 400.0
## The physics layer of the asteroids
const ASTEROID_MASK = 4
## How far around its target the bot goes when an empty rock is in the way, in radians
const WALL_SIDESTEP = 0.6

var game: Node2D
var strategy: Array = []
var strategy_name = "balanced"
var aim_error = 0.08
var _multipliers = {"price": 1.0, "ore": 1.0, "enemy_hp": 1.0, "enemy_dps": 1.0}

var _sector = -1
var _sector_start_time = 0.0
var _time = 0.0
var _shopping_timer = 0.0
var _pilot_must_jump = false
var _finished = false
var _stats = {}
var _aim_offset = 0.0
var _retreating = false
## Since when the pilot has nothing to do
var _idle_time = 0.0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	Dialogue.enabled = false
	# Plays before anything else moves, the evacuation included
	process_physics_priority = -2
	var args = _parse_args()
	strategy_name = args.get("strategy", "balanced")
	strategy = STRATEGIES[strategy_name].duplicate()
	if args.has("mothership"):
		for branch in (["ARTILLERY", "RAMPART"] if args.mothership == "both" else [args.mothership.to_upper()]):
			_add_mothership_rules(branch)
	aim_error = float(args.get("aim", aim_error))
	for key in _multipliers:
		_multipliers[key] = float(args.get(key, 1.0))
	seed(int(args.get("seed", 1)))
	_scale_prices(ShipCatalog.catalog.ships, _multipliers.price)
	_scale_prices(ShipCatalog.catalog.transport_upgrades, _multipliers.price)
	_scale_prices(ShipCatalog.catalog.mother_ship_upgrades, _multipliers.price)

	get_tree().node_added.connect(_on_node_added)
	FlockResources.reset()
	FlockResources.resources_change.connect(_on_resources_change)
	Events.dead_ship.connect(_on_dead_ship)
	Events.mothership_hp_changed.connect(func(_health, _max, difference): _count_damage("mothership_damage", difference))
	Events.game_over.connect(_on_game_over)
	Events.pilot_must_jump.connect(func(): _pilot_must_jump = true)
	Events.ship_upgraded.connect(func(_ship): _stats.upgrades += 1)

	game = load(args.get("game", "res://game/Game.tscn")).instantiate()
	if args.has("recipe"):
		_play_only(args.recipe, int(args.get("difficulty", 3)))
	# The bot must not beat the player's record
	game.keep_record = false
	add_child(game)

## The first level once the fleet has its first few ships, the second one after the first big ships, the last one at the end.
## The levels come one after the other: a rule applies once the catalog offers its level.
func _add_mothership_rules(branch: String):
	strategy.append([M.MOTHER_SHIP, M[branch + "_3"], 1])
	strategy.insert(mini(10, strategy.size()), [M.MOTHER_SHIP, M[branch + "_2"], 1])
	strategy.insert(mini(4, strategy.size()), [M.MOTHER_SHIP, M[branch], 1])

## Ends the campaign with a single generated sector, in place of the one the game starts from
func _play_only(recipe: String, difficulty: int):
	game.worlds.resize(game.first_world + 1)
	game.planned_sectors[game.first_world] = SectorGenerator.plan(
		load("res://world/generator/recipes/%s.tres" % recipe), difficulty, randi())

func _parse_args() -> Dictionary:
	var args = {}
	for arg in OS.get_cmdline_user_args():
		var parts = arg.split("=", true, 1)
		if parts.size() == 2:
			args[parts[0]] = parts[1]
	return args

func _scale_prices(elements: Array, multiplier: float):
	for element in elements:
		element.price = maxi(1, roundi(element.price * multiplier))
		_scale_prices(element.upgrades, multiplier)

## Enemies and rocks are tuned as they show up, before their _ready
func _on_node_added(node: Node):
	if node.is_in_group(Groups.ENEMY) and "kill_bonus" in node:
		node.kill_bonus = maxi(1, roundi(node.kill_bonus * _multipliers.ore))
	elif node is RigidBody2D and node.has_method("resize"):
		node.kill_bonus = maxi(1, roundi(node.kill_bonus * _multipliers.ore))
	elif node is HealthSystem and node.get_parent() is AbstractCivilianShip and not node.get_parent() is MotherShip:
		var count = func(_health, _max, difference): _count_damage("fleet_damage", difference)
		if not node.has_meta("counted"):
			node.set_meta("counted", true)
			node.hp_changed.connect(count)
	elif node is HealthSystem and node.get_parent().is_in_group(Groups.ENEMY):
		node.max_health = maxi(1, roundi(node.max_health * _multipliers.enemy_hp))
	elif "shots_per_second" in node and node.get_parent() != null and node.get_parent().get_parent() != null \
			and node.get_parent().get_parent().is_in_group(Groups.ENEMY):
		node.shots_per_second *= _multipliers.enemy_dps

func _physics_process(delta):
	if _finished or game == null or game.world == null:
		return
	if game.current_world != _sector:
		_start_sector(game.current_world)
	if get_tree().paused:
		return
	_time += delta
	if _time - _sector_start_time > SECTOR_TIMEOUT:
		_end_sector("timeout")
		_finish()
		return
	_track_mothership()
	if OS.get_cmdline_user_args().has("verbose=1") and Engine.get_physics_frames() % 600 == 0:
		print("[sector %d, %.0fs] enemies %d, nodes %d, ore %d, pilot hp %d, retreating %s" % [_sector, _time - _sector_start_time,
			get_tree().get_nodes_in_group(Groups.ENEMY).size(), get_tree().get_node_count(), FlockResources.get_resources(),
			game.world.player.health_system.health, _retreating])
	_fly_pilot(delta)
	_shopping_timer -= delta
	if _shopping_timer <= 0.0:
		_shopping_timer = SHOPPING_PERIOD
		_shop()

# --- Sectors and stats ---

func _start_sector(index: int):
	if _sector >= 0:
		_end_sector("through")
	if index >= game.worlds.size():
		_finish()
		return
	_sector = index
	_sector_start_time = _time
	_pilot_must_jump = false
	_retreating = false
	_stats = {
		"sector": index,
		"strategy": strategy_name,
		"ore_start": FlockResources.get_resources(),
		"ore_earned": 0,
		"ore_spent": 0,
		"upgrades": 0,
		"ships_start": _fleet_ships().size(),
		"passengers_start": _passengers(),
		"ships_lost": 0,
		"passengers_lost": 0,
		"enemies_killed": 0,
		"fleet_damage": 0,
		"mothership_damage": 0,
		"mothership_min_hp": 1.0,
		"pilot_min_hp": 1.0,
		# Seconds with nothing to shoot, mine nor rescue: before the fleet goes through the wormhole, then while it does
		"idle_route": 0.0,
		"idle_evacuation": 0.0,
		"longest_idle": 0.0,
	}
	_idle_time = 0.0

func _end_sector(outcome: String):
	_stats.outcome = outcome
	_stats.duration = snappedf(_time - _sector_start_time, 0.1)
	_stats.erase("_last_ore")
	_stats.ore_end = FlockResources.get_resources()
	_stats.ships_end = _fleet_ships().size()
	_stats.fleet = _fleet_composition()
	_stats.mothership_min_hp = snappedf(_stats.mothership_min_hp, 0.01)
	_stats.pilot_min_hp = snappedf(_stats.pilot_min_hp, 0.01)
	for stat in ["idle_route", "idle_evacuation", "longest_idle"]:
		_stats[stat] = snappedf(_stats[stat], 0.1)
	print("BALANCE ", JSON.stringify(_stats))

func _finish():
	_finished = true
	Engine.time_scale = 1.0
	get_tree().quit(0)

func _on_game_over(reason):
	if _finished:
		return
	_end_sector("pilot_died" if reason == GameOver.Reasons.PLAYER_DIED else "mothership_died")
	_finish()

func _on_resources_change():
	# The ore the game starts with, before the first sector
	if _stats.is_empty():
		return
	var amount = FlockResources.get_resources()
	var difference = amount - _stats.get("_last_ore", _stats.get("ore_start", 0))
	if difference > 0:
		_stats.ore_earned += difference
	_stats._last_ore = amount

## What the hulls of the fleet take: finer than the lost ships
func _count_damage(stat: String, difference: int):
	if difference < 0 and not _stats.is_empty():
		_stats[stat] -= difference

func _on_dead_ship(ship: Node):
	if _stats.is_empty():
		return
	if ship.is_in_group(Groups.ENEMY):
		_stats.enemies_killed += 1
	elif ship is AbstractCivilianShip and ship.is_in_group(Groups.FLOCK) and not ship is MotherShip:
		_stats.ships_lost += 1
		_stats.passengers_lost += ship.number_of_passengers

func _track_mothership():
	var world = game.world
	if is_instance_valid(world.mother_ship):
		var health: HealthSystem = world.mother_ship.get_node("HealthSystem")
		_stats.mothership_min_hp = minf(_stats.mothership_min_hp, float(health.health) / health.max_health)
	var pilot_health: HealthSystem = world.player.health_system
	_stats.pilot_min_hp = minf(_stats.pilot_min_hp, float(pilot_health.health) / pilot_health.max_health)

func _fleet_ships() -> Array:
	return (get_tree().get_nodes_in_group(Groups.FLOCK) + get_tree().get_nodes_in_group(Groups.JUMPED)).filter(
		func(ship): return ship is AbstractCivilianShip and not ship is MotherShip)

func _passengers() -> int:
	var total = 0
	for ship in _fleet_ships():
		total += ship.number_of_passengers
	return total

func _fleet_composition() -> Dictionary:
	var composition = {}
	for ship in _fleet_ships():
		var model = ShipCatalog.ShipModels.find_key(ship.ship_model)
		composition[model] = composition.get(model, 0) + 1
	return composition

# --- Upgrades ---

func _shop():
	var ships = get_tree().get_nodes_in_group(Groups.FLOCK).filter(
		func(ship): return ship is AbstractCivilianShip and ship.can_be_upgraded() and not ship.is_queued_for_deletion())
	var upgradable_count = ships.filter(func(ship): return not ship is MotherShip).size()
	for rule in strategy:
		var from = rule[0]
		var to = rule[1]
		var limit = rule[2]
		if _count_line(ships, to) >= mini(limit, upgradable_count):
			continue
		var candidates = ships.filter(func(ship): return ship.ship_model == from)
		if candidates.is_empty():
			continue
		var upgrade = _catalog_upgrade(candidates[0], to)
		if upgrade == null:
			continue
		if upgrade.price > FlockResources.get_resources():
			# Saves up for it
			return
		# The ship closest to the mothership: the one most likely to be in the fights
		var mother_ship = game.world.mother_ship
		if is_instance_valid(mother_ship):
			candidates.sort_custom(func(a, b):
				return a.global_position.distance_squared_to(mother_ship.global_position) \
					< b.global_position.distance_squared_to(mother_ship.global_position))
		FlockResources.spend_resource(upgrade.price)
		_stats.ore_spent += upgrade.price
		_stats._last_ore = FlockResources.get_resources()
		candidates[0].upgrade(upgrade)
		return

## Ships that are of that kind, or became something from it
func _count_line(ships: Array, model: int) -> int:
	var line = [model]
	var element = _find_element(ShipCatalog.catalog.ships + ShipCatalog.catalog.transport_upgrades, model)
	if element != null:
		line += _descendants(element)
	return ships.filter(func(ship): return ship.ship_model in line).size()

func _descendants(element) -> Array:
	var models = []
	for upgrade in element.upgrades:
		models.append(upgrade.ship_model)
		models += _descendants(upgrade)
	return models

func _find_element(elements: Array, model: int):
	for element in elements:
		if element.ship_model == model:
			return element
		var found = _find_element(element.upgrades, model)
		if found != null:
			return found
	return null

func _catalog_upgrade(ship: AbstractCivilianShip, model: int):
	for upgrade in ShipCatalog.upgrades_of(ship):
		if upgrade.ship_model == model:
			return upgrade
	return null

# --- Pilot ---

func _fly_pilot(delta: float):
	var world: AbstractWorld = game.world
	var player: Player = world.player
	if not player.controls_enabled or not is_instance_valid(world.mother_ship):
		return
	var mother_ship = world.mother_ship
	var target: Node2D = null
	var destination = mother_ship.global_position + ESCORT_OFFSET.rotated(mother_ship.rotation)
	var shoot = false
	var rescuing = false
	var health: HealthSystem = player.health_system
	var health_ratio = float(health.health) / health.max_health
	if health_ratio < RETREAT_HEALTH:
		_retreating = true
	elif health_ratio > BACK_IN_FIGHT_HEALTH:
		_retreating = false

	if _pilot_must_jump:
		destination = world.wormhole.global_position
	elif world.regroup != null and not world.regroup.stranded().is_empty():
		destination = Helpers.find_nearest_node(player, world.regroup.stranded()).global_position
	elif _retreating and _is_worth_retreating(world, player):
		destination = _healing_spot(world)
	else:
		target = _pick_target(world, player)
		# Off the route: only when no enemy is around, and before the fleet leaves
		var castaways = get_tree().get_nodes_in_group(Groups.STRANDED)
		var is_free = (target == null or not target.is_in_group(Groups.ENEMY)) and not world.evacuation.is_active
		if is_free and not castaways.is_empty():
			target = null
			rescuing = true
			destination = Helpers.find_nearest_node(player, castaways).global_position
		if target != null:
			shoot = true
			var away = (player.global_position - target.global_position).normalized()
			if away == Vector2.ZERO:
				away = Vector2.RIGHT
			if _is_behind_a_wall(player, target):
				# Around the rock, as a player would, until the way is clear
				away = away.rotated(WALL_SIDESTEP)
			destination = target.global_position + away * STANDOFF

	_count_idle_time(delta, target == null and not rescuing and not _retreating and not _pilot_must_jump
		and (world.regroup == null or world.regroup.stranded().is_empty()))
	player.freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC
	player.freeze = true
	player.global_position = player.global_position.move_toward(destination, player.max_speed * delta)

	var aim_point = destination
	if target != null:
		aim_point = _lead(player, target)
	var wanted = (aim_point - player.global_position).angle() + _aim_offset
	player.rotation = rotate_toward(player.rotation, wanted, PILOT_TURN_RATE * delta)
	if shoot and absf(angle_difference(player.rotation, wanted)) < FIRE_ANGLE \
			and player.global_position.distance_to(target.global_position) < FIRE_DISTANCE:
		player._shoot()
		# A new aim error for every shot, like a hand that shakes
		_aim_offset = randfn(0.0, aim_error)

## An empty rock stops the bullets on their way. One with ore is worth shooting anyway.
func _is_behind_a_wall(player: Node2D, target: Node2D) -> bool:
	var ray = PhysicsRayQueryParameters2D.create(player.global_position, target.global_position, ASTEROID_MASK)
	var hit = player.get_world_2d().direct_space_state.intersect_ray(ray)
	return not hit.is_empty() and hit.collider != target and not hit.collider.is_in_group(Groups.RESOURCES_DEPOSIT)

## The player gets bored when it lasts
func _count_idle_time(delta: float, idle: bool):
	_idle_time = _idle_time + delta if idle else 0.0
	if idle:
		_stats["idle_evacuation" if game.world.evacuation.is_active else "idle_route"] += delta
		_stats.longest_idle = maxf(_stats.longest_idle, _idle_time)

## With nobody to heal it nor to run from, the pilot would hide forever: back to the objectives
func _is_worth_retreating(world: AbstractWorld, player: Node2D) -> bool:
	if not _healers().is_empty():
		return true
	var target = _pick_target(world, player)
	return target != null and target.is_in_group(Groups.ENEMY)

func _healers() -> Array:
	return get_tree().get_nodes_in_group(Groups.FLOCK).filter(
		func(ship): return ship.get("ship_model") in [M.SMALL_HEAL, M.SMALL_HEAL_2, M.HEAL, M.HEAL_2])

## Next to a healing ship, or behind the mothership if there is none
func _healing_spot(world: AbstractWorld) -> Vector2:
	var healers = _healers()
	if not healers.is_empty():
		return Helpers.find_nearest_node(world.player, healers).global_position + Vector2(0, 60)
	return world.mother_ship.global_position - Vector2.from_angle(world.mother_ship.rotation) * 250.0

## Enemies close to the fleet or the pilot first, then rocks drifting toward the fleet,
## then rocks to mine
func _pick_target(world: AbstractWorld, player: Node2D) -> Node2D:
	var fleet_center = world.mother_ship.global_position
	var enemies = get_tree().get_nodes_in_group(Groups.ENEMY).filter(func(enemy):
		return enemy.process_mode != Node.PROCESS_MODE_DISABLED and (
			enemy.global_position.distance_to(fleet_center) < THREAT_RANGE
			or enemy.global_position.distance_to(player.global_position) < PILOT_THREAT_RANGE))
	if not enemies.is_empty():
		return Helpers.find_nearest_node(player, enemies)
	var drifting = get_tree().get_nodes_in_group(Groups.DRIFTING_ASTEROIDS).filter(func(rock):
		return rock.global_position.distance_to(fleet_center) < THREAT_RANGE)
	if not drifting.is_empty():
		return Helpers.find_nearest_node(player, drifting)
	var deposits = get_tree().get_nodes_in_group(Groups.RESOURCES_DEPOSIT).filter(func(rock):
		return rock.global_position.distance_to(fleet_center) < MINING_RANGE)
	if not deposits.is_empty():
		return Helpers.find_nearest_node(player, deposits)
	return null

## Where to shoot so that the bullet meets the target
func _lead(player: Node2D, target: Node2D) -> Vector2:
	var velocity = Vector2.ZERO
	if "linear_velocity" in target:
		velocity = target.linear_velocity
	if "velocity" in target and target.velocity is Vector2:
		velocity = target.velocity
	var bullet_speed = player.turret.bullet_speed if "bullet_speed" in player.turret else 500.0
	var time = player.global_position.distance_to(target.global_position) / bullet_speed
	return target.global_position + velocity * time
