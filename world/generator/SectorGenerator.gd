extends RefCounted
class_name SectorGenerator

## Makes sectors at random from a recipe. The difficulty gives an amount of threat, spent on enemies.
## In two steps: plan() decides what is in the sector, build() puts it in the scene (see GeneratedWorld).

## Threat of a sector of difficulty 1, and how much each difficulty adds, before the recipe's multiplier
const BASE_THREAT = 8.0
const THREAT_PER_DIFFICULTY = 6.0
const MAX_ENEMIES_PER_WAVE = 6
## Past that difficulty, for the fleets full of upgrades: the enemies get stronger instead of only more numerous,
## which would mostly give more ore, and the waves can be bigger
const ELITE_DIFFICULTY = 4
const STRENGTH_PER_DIFFICULTY = 0.1
## They are after the civilians too, then: none of them comes from ahead, where the mothership is alone.
## The patrols come from up to that angle on each side of the rear.
const ELITE_PATROL_ANGLE = PI * 0.6

## The route goes to the right, up or down by that angle at most
const MAX_ROUTE_ANGLE = PI / 3.0
## Where the pilot starts, behind the mothership
const PLAYER_DISTANCE = 300.0

## When the waves and the showers come, as progress of the fleet
const FIRST_EVENT = 0.12
const LAST_EVENT = 0.7
## The enemies there from the start reach the fleet that many seconds after it, at the soonest and at the latest,
## if they fly at that speed
const PATROL_DELAY = Vector2(8.0, 40.0)
const PATROL_SPEED = 70.0
const PATROL_MIN_DISTANCE = 1000.0
## Enemies of a patrol fly together
const PATROL_SIZE = Vector2i(1, 3)
const PATROL_SPREAD = 160.0

const ASTEROID_SPACING = 150.0
const FIELD_RADIUS = 260.0
## Asteroids stay that far from the start of the fleet, and from the wormhole
const START_CLEARANCE = 450.0
const WORMHOLE_CLEARANCE = 350.0
const PLACING_TRIES = 30
## The fleet is that far from the wormhole when the evacuation starts: Evacuation.start_distance
const EVACUATION_DISTANCE = 400.0

const STRANDED_SPACING = 80.0
const STRANDED_RADIUS = 220.0

## The castaways are somewhere along that part of the route
const CASTAWAYS_ALONG = Vector2(0.15, 0.85)
## No enemy shows up closer to them, nor any asteroid
const CASTAWAYS_ENEMY_CLEARANCE = 1000.0
const CASTAWAYS_ASTEROID_CLEARANCE = 450.0
## The ships are around the center, out of the way of a planet and its debris, within reach of each other
const CASTAWAYS_RADIUS = Vector2(330.0, 390.0)
const CASTAWAYS_DRIFTING_RADIUS = Vector2(70.0, 160.0)

## How far the background may be moved: the nebulae and planets are elsewhere
const BACKGROUND_RANGE = 25000.0

const ASTEROID_SCENE = preload("res://world/asteroids/Asteroid.tscn")

const WAVE_MESSAGES = {
	SectorEvent.Direction.AHEAD: ["Hostiles dead ahead!", "They're cutting off our route!"],
	SectorEvent.Direction.BEHIND: ["Bandits on our six!", "Hostiles closing in from behind!"],
	SectorEvent.Direction.LEFT: ["Hostiles on our left flank!", "Contacts to port!"],
	SectorEvent.Direction.RIGHT: ["Hostiles on our right flank!", "Contacts to starboard!"],
}
const WARP_IN_MESSAGES = ["Ships jumping in right on top of us!", "Rifts opening all around! It's an ambush!"]
const SHOWER_MESSAGES = {
	SectorEvent.Direction.LEFT: ["Meteor shower, port side!"],
	SectorEvent.Direction.RIGHT: ["Meteor shower, starboard!"],
}
const EVACUATION_MESSAGES = ["Here they come! Hold the line!", "They won't let us go!"]

var _random = RandomNumberGenerator.new()
var _plan = SectorPlan.new()

## What the recipe gives for that seed: always the same thing
static func plan(recipe: SectorRecipe, difficulty: int, sector_seed: int) -> SectorPlan:
	return SectorGenerator.new()._make(recipe, difficulty, sector_seed)

static func threat_for(recipe: SectorRecipe, difficulty: int) -> float:
	return (BASE_THREAT + THREAT_PER_DIFFICULTY * (difficulty - 1)) * recipe.threat

static func strength_for(difficulty: int) -> float:
	return 1.0 + STRENGTH_PER_DIFFICULTY * maxi(difficulty - ELITE_DIFFICULTY, 0)

static func max_wave_size(difficulty: int) -> int:
	return MAX_ENEMIES_PER_WAVE + maxi(difficulty - ELITE_DIFFICULTY, 0)

func _make(recipe: SectorRecipe, difficulty: int, sector_seed: int) -> SectorPlan:
	_random.seed = sector_seed
	_plan.recipe = recipe
	_plan.difficulty = difficulty
	_plan.sector_seed = sector_seed
	_plan.route = Vector2.from_angle(_random.randf_range(-MAX_ROUTE_ANGLE, MAX_ROUTE_ANGLE)) * _range(recipe.route_length)
	_plan.intro = _pick(recipe.intros) if not recipe.intros.is_empty() else ""
	_plan.tint = _pick(recipe.tints) if not recipe.tints.is_empty() else Color.WHITE
	_plan.background_place = Vector2(_random.randf_range(-1.0, 1.0), _random.randf_range(-1.0, 1.0)) * BACKGROUND_RANGE

	_place_asteroids()
	_place_stranded_ships()
	_place_enemies()
	# Last: away from all the rest
	_place_castaways()
	return _plan

# --- Enemies ---

func _place_enemies():
	var recipe = _plan.recipe
	var threat = threat_for(recipe, _plan.difficulty)
	var wave_count = _range(recipe.waves)
	var waves_share = recipe.waves_share if wave_count > 0 else 0.0
	var shares = recipe.patrols_share + waves_share + recipe.evacuation_share
	if shares > 0.0:
		_place_patrols(_buy(threat * recipe.patrols_share / shares))

	var events: Array[SectorEvent] = []
	for i in wave_count:
		var wave = _wave(threat * waves_share / shares / wave_count if shares > 0.0 else 0.0)
		if wave != null:
			events.append(wave)
	for i in _range(recipe.meteor_showers):
		events.append(_meteor_shower())
	_schedule(events)

	if shares > 0.0:
		_plan.evacuation_wave = _wave(threat * recipe.evacuation_share / shares, true)

func _is_elite() -> bool:
	return _plan.difficulty > ELITE_DIFFICULTY

## Enemies worth that much threat, at most
func _buy(threat: float, max_count := 100) -> Array[EnemyOption]:
	var bought: Array[EnemyOption] = []
	while bought.size() < max_count:
		var affordable = _plan.recipe.enemies.filter(func(option):
			return option.threat <= threat and option.min_difficulty <= _plan.difficulty and option.weight > 0.0 \
				and (not option.support or _has_room_for_support(bought)))
		if affordable.is_empty():
			break
		var weights = PackedFloat32Array(affordable.map(func(option): return option.weight))
		var option: EnemyOption = affordable[_random.rand_weighted(weights)]
		bought.append(option)
		threat -= option.threat
		_plan.threat += option.threat
	return bought

func _has_room_for_support(bought: Array[EnemyOption]) -> bool:
	var supports = bought.filter(func(option): return option.support).size()
	return (supports + 1) * 2 <= bought.size() - supports

## Small groups coming from everywhere, one after the other
func _place_patrols(options: Array[EnemyOption]):
	var groups = []
	while not options.is_empty():
		var size = mini(_range(PATROL_SIZE), options.size())
		groups.append(options.slice(0, size))
		options = options.slice(size)
	for i in groups.size():
		var delay = lerpf(PATROL_DELAY.x, PATROL_DELAY.y, (i + _random.randf()) / groups.size())
		var distance = maxf(delay * PATROL_SPEED, PATROL_MIN_DISTANCE)
		var angle = _random.randf() * TAU
		if _is_elite():
			angle = _plan.route.angle() + PI + remap(angle, 0.0, TAU, -ELITE_PATROL_ANGLE, ELITE_PATROL_ANGLE)
		var center = Vector2.from_angle(angle) * distance
		for j in groups[i].size():
			var side = center.normalized().orthogonal() * (j - (groups[i].size() - 1) / 2.0) * PATROL_SPREAD
			_plan.patrols.append({"option": groups[i][j], "position": center + side})

## Null when there is not enough threat for a single enemy
func _wave(threat: float, evacuation := false) -> SectorEvent:
	var options = _buy(threat, max_wave_size(_plan.difficulty))
	if options.is_empty():
		return null
	var event = SectorEvent.new()
	event.enemies.assign(options.map(func(option): return option.scene))
	if evacuation:
		# Never from the wormhole
		event.direction = _pick([SectorEvent.Direction.BEHIND, SectorEvent.Direction.LEFT, SectorEvent.Direction.RIGHT])
		event.message = _pick(EVACUATION_MESSAGES)
	elif _random.randf() < _plan.recipe.warp_in_chance:
		event.warp_in = true
		event.message = _pick(WARP_IN_MESSAGES)
	else:
		var directions = WAVE_MESSAGES.keys()
		if _is_elite():
			directions.erase(SectorEvent.Direction.AHEAD)
		event.direction = _pick(directions)
		event.message = _pick(WAVE_MESSAGES[event.direction])
	return event

func _meteor_shower() -> SectorEvent:
	var event = SectorEvent.new()
	event.direction = _pick(SHOWER_MESSAGES.keys())
	event.message = _pick(SHOWER_MESSAGES[event.direction])
	event.drifting_asteroids = _range(_plan.recipe.meteors_per_shower)
	event.asteroid_speed = 130.0
	event.asteroid_spread = 1000.0
	event.asteroid_scale = 0.55
	return event

## In a random order, spread along the route
func _schedule(events: Array[SectorEvent]):
	while not events.is_empty():
		_plan.events.append(events.pop_at(_random.randi_range(0, events.size() - 1)))
	for i in _plan.events.size():
		# In the first part of its slot, so that two events never come together
		var slot = (i + _random.randf() * 0.5) / _plan.events.size()
		_plan.events[i].at_progress = lerpf(FIRST_EVENT, LAST_EVENT, slot)

# --- Asteroids and stranded ships ---

func _place_asteroids():
	var recipe = _plan.recipe
	var fields = _range(recipe.asteroid_fields)
	for i in fields:
		var along = lerpf(0.2, 0.9, (i + _random.randf()) / fields)
		var side = _plan.route.normalized().orthogonal() * _range(recipe.field_distance) * _pick([-1, 1])
		var center = _plan.route * along + side
		for j in _range(recipe.asteroids_per_field):
			var place = _free_place(center, FIELD_RADIUS, ASTEROID_SPACING, _plan.asteroids)
			if place != Vector2.INF:
				_plan.asteroids.append(place)

func _place_stranded_ships():
	var recipe = _plan.recipe
	var count = _range(recipe.stranded_ships)
	if count == 0 or recipe.stranded_scenes.is_empty():
		return
	var center = Vector2.from_angle(_random.randf() * TAU) * _range(recipe.stranded_distance)
	var places: Array[Vector2] = []
	for i in count:
		var place = _free_place(center, STRANDED_RADIUS, STRANDED_SPACING, places)
		if place == Vector2.INF:
			continue
		places.append(place)
		_plan.stranded.append({"scene": _pick(recipe.stranded_scenes), "position": place, "rotation": _random.randf() * TAU})

## Off the route, where no enemy shows up. None if there is no such place.
func _place_castaways():
	var recipe = _plan.recipe
	if _random.randf() >= recipe.castaways_chance or recipe.castaway_scenes.is_empty() or recipe.castaway_groups.is_empty():
		return
	var enemies = _enemy_places()
	var aside = _plan.route.normalized().orthogonal()
	for i in PLACING_TRIES:
		var place = _plan.route * _random.randf_range(CASTAWAYS_ALONG.x, CASTAWAYS_ALONG.y) \
			+ aside * _range(recipe.castaway_distance) * _pick([-1, 1])
		if enemies.all(func(enemy): return enemy.distance_to(place) >= CASTAWAYS_ENEMY_CLEARANCE) \
				and _plan.asteroids.all(func(asteroid): return asteroid.distance_to(place) >= CASTAWAYS_ASTEROID_CLEARANCE):
			_plan.castaways_place = place
			_plan.castaway_group = _pick(recipe.castaway_groups)
			break
	if _plan.castaway_group == null:
		return
	var radius = CASTAWAYS_RADIUS if _circles(_plan.castaway_group) else CASTAWAYS_DRIFTING_RADIUS
	var count = _range(recipe.castaway_ships)
	var first_angle = _random.randf() * TAU
	for i in count:
		var angle = first_angle + (i + _random.randf_range(-0.2, 0.2)) * TAU / count
		_plan.castaways.append({
			"scene": _pick(recipe.castaway_scenes),
			"position": Vector2.from_angle(angle) * _random.randf_range(radius.x, radius.y),
			# Along its orbit
			"rotation": angle + PI / 2.0,
		})

func _circles(group: PackedScene) -> bool:
	var castaways: Castaways = group.instantiate()
	var circles = castaways.orbit_speed != 0.0
	castaways.free()
	return circles

## Where the enemies show up. Not the ones jumping in, next to the pilot.
func _enemy_places() -> Array[Vector2]:
	var places: Array[Vector2] = []
	places.assign(_plan.patrols.map(func(patrol): return patrol.position))
	for event in _plan.events + [_plan.evacuation_wave]:
		if event == null or event.enemies.is_empty() or event.warp_in:
			continue
		var fleet = _plan.route * event.at_progress
		if event == _plan.evacuation_wave:
			fleet = _plan.route - _plan.route.normalized() * EVACUATION_DISTANCE
		places.append(fleet + SectorEventSpawner.direction_vector(event.direction, _plan.route.normalized()) * event.distance)
	return places

## Somewhere around the center, away from the others, from the fleet and from the wormhole. INF if there is no room.
func _free_place(center: Vector2, radius: float, spacing: float, others: Array[Vector2]) -> Vector2:
	for i in PLACING_TRIES:
		var place = center + Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf()) * radius
		if place.length() > START_CLEARANCE and place.distance_to(_plan.route) > WORMHOLE_CLEARANCE \
				and others.all(func(other): return other.distance_to(place) >= spacing):
			return place
	return Vector2.INF

func _range(limits: Vector2i) -> int:
	return _random.randi_range(limits.x, limits.y)

## Not Array.pick_random(): it doesn't follow the seed
func _pick(choices: Array):
	return choices[_random.randi_range(0, choices.size() - 1)]

# --- Scene ---

## Puts what is planned in the sector. Before it enters the tree.
static func build(plan: SectorPlan, world: AbstractWorld):
	var start = world.mother_ship.position
	world.mother_ship.rotation = plan.route.angle()
	world.wormhole.position = start + plan.route
	world.player.position = start - plan.route.normalized() * PLAYER_DISTANCE
	world.background.tint = plan.tint
	world.background.place = plan.background_place

	world.mission = plan.recipe.mission
	world.intro_message = plan.intro
	world.events = plan.events
	world.enemy_strength = strength_for(plan.difficulty)
	world.evacuation.wave = plan.evacuation_wave
	for place in plan.asteroids:
		_add(world.asteroids, ASTEROID_SCENE, start + place)
	for patrol in plan.patrols:
		var enemy = _add(world.enemies, patrol.option.scene, start + patrol.position)
		enemy.rotation = (-patrol.position).angle()
		enemy.strengthen(world.enemy_strength)
	if not plan.stranded.is_empty():
		_add_regroup(plan, world, start)
	if plan.castaway_group != null:
		var castaways = plan.castaway_group.instantiate()
		castaways.name = "Castaways"
		castaways.position = start + plan.castaways_place
		world.add_child(castaways)
		for ship in plan.castaways:
			_add(castaways, ship.scene, ship.position).rotation = ship.rotation

static func _add(parent: Node, scene: PackedScene, place: Vector2) -> Node2D:
	var node: Node2D = scene.instantiate()
	node.position = place
	parent.add_child(node)
	return node

## The fleet waits for the pilot to bring the stranded ships back
static func _add_regroup(plan: SectorPlan, world: AbstractWorld, start: Vector2):
	var regroup = FleetRegroup.new()
	regroup.name = "Regroup"
	world.add_child(regroup)
	for ship in plan.stranded:
		_add(regroup, ship.scene, start + ship.position).rotation = ship.rotation
	var objective = Objective.new()
	objective.type = Objective.Type.RESCUE_SHIPS
	objective.text = plan.recipe.mission
	world.objectives = [objective] as Array[Objective]
	world.keep_mission_visible = true
