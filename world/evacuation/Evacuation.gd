extends Node
class_name Evacuation

## The end of a sector: once the mothership is close to the open wormhole, it moves aside and stands
## across the route, as a barrier, while the civilians go straight on into the wormhole, under attack.
## Then the mothership rushes in, and the pilot goes last.

## Once the mothership is this close to the open wormhole, it moves aside: not too early, or it leaves its fleet far behind
## and the civilians go through, one after the other
@export var start_distance = 400.0
## Enemies attacking while the civilians go through. Its progress is not used.
@export var wave: SectorEvent
## More waves while the civilians go through: a horde of small enemies coming from everywhere,
## or meteors, so that the pilot has something to do.
## Each wave comes once that share of the civilians is through, its progress from 0 to 1.
## The last ones are the safest to make big: few civilians are left to protect by then.
@export var horde: Array[SectorEvent] = []
## Then more enemies like the ones of the wave keep coming, without end, until the pilot jumps: going back
## for ships to save is a race. Nobody comes if the sector has no wave.
## The first ones come that many seconds after the wave: right after a fleet that nobody delays is through
@export_range(5.0, 120.0, 1.0) var reinforcements_delay = 36.0
## Seconds between the next ones
@export_range(5.0, 60.0, 1.0) var reinforcements_interval = 14.0
## Each time, they are that many more than the time before
@export_range(0, 5) var reinforcements_growth = 1
## No reinforcements while that many enemies are around: the game would slow down
@export_range(1, 60) var max_enemies = 30
@export var reinforcements_message = "More of them! They just keep coming!"
## The mothership hurries to step aside, then to jump: its speed is multiplied by that much.
## The civilians keep the pace of the fleet.
@export_range(1.0, 10.0, 0.5) var speed_boost = 2.5
## A ship brought back while the fleet is going through rushes to the wormhole: its speed is multiplied by that much
@export_range(1.0, 10.0, 0.5) var late_speed_boost = 5.0
@export_multiline var mothership_jump_message = "We're jumping! Follow us, pilot!"

## Said by the mothership, in a bubble above it, when it steps aside
@export var guard_announcement = "Go on ahead! We'll hold the line!"
## From the outermost ship of the fleet to the mothership standing aside, across the route
@export_range(0.0, 500.0, 10.0) var guard_margin = 120.0
## From there to the wormhole, along the route
@export_range(0.0, 600.0, 10.0) var guard_distance = 120.0

## A ship passing by the wormhole, too far aside to touch it, is sucked in from that far at most.
## Farther, it turns back to it.
const PASSING_REACH = 250.0
@export_group("Into the wormhole")
## Ships keep their momentum when entering the wormhole, then curve toward its center
## and speed up, shrinking as they get closer
@export_range(0.0, 2000.0, 10.0) var swallow_acceleration = 350.0
@export_range(100.0, 3000.0, 10.0) var swallow_max_speed = 900.0
@export_range(0.5, 20.0, 0.5) var swallow_turn_rate = 6.0
const SWALLOW_MIN_SCALE = 0.05
## The reinforcements show up at least that far from the ships waiting for the pilot, if they can
const STRANDED_CLEARANCE = 850.0
## How long the pilot takes to aim at the center of the wormhole, when it faces away from it. Less when it has less to turn.
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var pilot_aim_duration = 0.4
## How long the pilot takes to be sucked into the wormhole
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var pilot_swallow_duration = 0.9
const SWALLOW_MAX_DURATION = 2.5

@onready var world: AbstractWorld = get_parent()

## The fleet is going through
var is_active = false
## Where the mothership faces while it guards the way: across the route
var _guard_facing = Vector2.ZERO
## Civilians when the evacuation started
var _civilians_at_start = 0
## Waves of the evacuation horde still to come, in order
var _horde: Array[SectorEvent] = []
## Before the next reinforcements
var _reinforcements_timer = 0.0
## How many times some came
var _reinforcements_sent = 0
var _mothership_jumping = false
## The fleet is through, the sector ends once the pilot is
var _waiting_for_pilot = false
var _pilot_jumping = false
## Ships being sucked into the wormhole: {ship, velocity, start_distance, on_swallowed}
var _swallowing: Array[Dictionary] = []

func _ready():
	Events.player_reached_wormhole.connect(_on_player_reached_wormhole)

## Before the ships move, thanks to its physics priority in the scene
func _physics_process(delta):
	_update_swallowing(delta)
	if world.started and not is_active and _is_in_reach():
		_start()
	if is_active and not _mothership_jumping:
		_hold_the_line()
		_catch_passing_ships()
	if is_active and not _pilot_jumping:
		_send_reinforcements(delta)
	# The last ship may be destroyed on its way instead of going through
	_check_done()

## The wormhole is open, and the mothership close to it
func _is_in_reach() -> bool:
	return world.wormhole.is_open and world.mother_ship != null \
		and world.mother_ship.global_position.distance_to(world.wormhole.global_position) < start_distance

## Before the evacuation starts under attack: the ships leave the formation right then,
## so the time its enemies take to come doesn't count. INF if it is not coming.
func seconds_to_attack() -> float:
	if is_active or not world.wormhole.is_open or world.mother_ship == null or not _is_attacked():
		return INF
	# Still waiting for the rest of the fleet
	if world.regroup != null and not world.regroup.is_regrouped():
		return INF
	var distance = world.mother_ship.global_position.distance_to(world.wormhole.global_position) - start_distance
	return maxf(distance, 0.0) / world.mother_ship.speed

## Meteors alone are no attack: the fleet keeps its cruise formation
func _is_attacked() -> bool:
	return ([wave] + horde).any(func(event): return event != null and not event.enemies.is_empty())

## The mothership steps aside, the civilians go straight on without it
func _start():
	is_active = true
	world.bark(guard_announcement)
	if wave != null:
		world.event_spawner.trigger(wave)
	_reinforcements_timer = reinforcements_delay
	_civilians_at_start = world.civilians().size()
	_horde.assign(horde)
	_horde.sort_custom(func(a, b): return a.at_progress < b.at_progress)
	_trigger_horde()

	_step_aside()
	for ship in world.civilians():
		ship.behavior.go_straight(world.route_heading, world.mother_ship.speed)
	world.mother_ship.boost_speed(speed_boost)
	_check_done()

## A ship that the pilot brings back that late has no place to take: it goes through on its own
func send_through(ship: AbstractCivilianShip):
	ship.boost_speed(late_speed_boost)
	ship.behavior.head_for(world.wormhole.global_position)

## The mothership leaves the way free: it goes and waits next to the wormhole, on the side where it has the least to move
func _step_aside():
	var mother_ship: MotherShip = world.mother_ship
	var across = world.route_heading.orthogonal()
	var reach = {across: 0.0, -across: 0.0}
	for ship in world.civilians():
		for side in reach:
			reach[side] = maxf(reach[side], (ship.behavior.target_position - mother_ship.global_position).dot(side))
	_guard_facing = across if reach[across] <= reach[-across] else -across
	mother_ship.behavior.head_for(world.wormhole.global_position - world.route_heading * guard_distance
		+ _guard_facing * (reach[_guard_facing] + guard_margin))

## Once aside, the mothership stands right across the route
func _hold_the_line():
	if world.mother_ship != null and world.mother_ship._movement_target_reached():
		world.mother_ship.rotation_target = _guard_facing.angle()

## The ships on the sides of the formation may go past the wormhole without touching it:
## it sucks them in when they are level with it
func _catch_passing_ships():
	var center = world.wormhole.global_position
	for ship in world.civilians():
		if not ship.behavior.is_going_straight() or (center - ship.global_position).dot(world.route_heading) > 0.0:
			continue
		if ship.global_position.distance_to(center) <= PASSING_REACH:
			_on_ship_entered_wormhole(ship)
		else:
			ship.behavior.head_for(center)

func _on_ship_entered_wormhole(ship: Node2D):
	# Already being swallowed
	if ship is AbstractShip and not ship.is_in_play():
		return
	if ship is MotherShip:
		if _mothership_jumping:
			_swallow(ship, _on_mothership_through)
	elif ship is AbstractCivilianShip and ship.is_in_group(Groups.FLOCK):
		_swallow(ship, func():
			ship.park_after_jump()
			_trigger_horde()
			_check_done())

## The last of the fleet is through: the pilot goes last
func _on_mothership_through():
	# Gone through: not left tiny in the middle of the wormhole. It comes back with unpark().
	world.mother_ship.visible = false
	# The enemies turn to the pilot, and to the ships brought back late, instead of circling around an empty place
	world.mother_ship.remove_from_group(Groups.ALLY)
	_waiting_for_pilot = true
	world.kills_pay = false
	Events.pilot_must_jump.emit()
	# Already in the wormhole: it will not enter it again
	if world.wormhole.overlaps_body(world.player):
		_swallow_pilot()

func _on_player_reached_wormhole():
	if _waiting_for_pilot:
		_swallow_pilot()

## The pilot aims at the center of the wormhole, dives straight into it, then the sector ends
func _swallow_pilot():
	if _pilot_jumping:
		return
	_pilot_jumping = true
	Events.pilot_jumping.emit()
	world.player.start_scripted_flight()
	world.player.health_system.invulnerable = true
	var center = world.wormhole.global_position
	var to_center = center - world.player.global_position
	# Right in the middle already: nowhere to aim at
	var turn = 0.0 if to_center.length() < 1.0 else angle_difference(world.player.rotation, to_center.angle())
	var tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(world.player, "rotation", world.player.rotation + turn, pilot_aim_duration * absf(turn) / PI) \
		.set_ease(Tween.EASE_IN_OUT)
	tween.chain().tween_property(world.player, "global_position", center, pilot_swallow_duration)
	tween.tween_property(world.player.sprites, "scale", Vector2.ONE * SWALLOW_MIN_SCALE, pilot_swallow_duration)
	# Fades out at the very end, instead of staying tiny in the middle of the wormhole
	tween.tween_property(world.player.sprites, "modulate:a", 0.0, pilot_swallow_duration * 0.3) \
		.set_delay(pilot_swallow_duration * 0.7)
	tween.chain().tween_callback(Events.convoy_reached_wormhole.emit)

## The fleet is through, only the pilot is left to chase
func is_waiting_for_pilot() -> bool:
	return _waiting_for_pilot

func _send_reinforcements(delta: float):
	if wave == null or wave.enemies.is_empty():
		return
	_reinforcements_timer -= delta
	if _reinforcements_timer > 0.0 or get_tree().get_nodes_in_group(Groups.ENEMY).size() >= max_enemies:
		return
	_reinforcements_timer = reinforcements_interval
	world.event_spawner.trigger(_next_reinforcements())
	_reinforcements_sent += 1

## The enemies of the wave, and a few more each time
func _next_reinforcements() -> SectorEvent:
	var event = SectorEvent.new()
	for i in wave.enemies.size() + _reinforcements_sent * reinforcements_growth:
		event.enemies.append(wave.enemies[i % wave.enemies.size()])
	event.distance = wave.distance
	event.spacing = wave.spacing
	event.scatter = maxf(wave.scatter, 80.0)
	event.direction = _reinforcements_direction(event.distance)
	# Nobody left to say it once the mothership is through
	if _reinforcements_sent == 0 and not _waiting_for_pilot:
		event.message = reinforcements_message
	return event

## From any side but the wormhole's, not right on the ships waiting for the pilot
func _reinforcements_direction(distance: float) -> SectorEvent.Direction:
	var directions = [SectorEvent.Direction.BEHIND, SectorEvent.Direction.LEFT, SectorEvent.Direction.RIGHT]
	var stranded = get_tree().get_nodes_in_group(Groups.STRANDED)
	var clear = directions.filter(func(direction):
		var place = world.event_spawner.wave_target().global_position \
			+ SectorEventSpawner.direction_vector(direction, world.route_heading) * distance
		return stranded.all(func(ship): return ship.global_position.distance_to(place) >= STRANDED_CLEARANCE))
	return (directions if clear.is_empty() else clear).pick_random()

## Sends the horde's waves whose share of the civilians is through
func _trigger_horde():
	if _mothership_jumping or _civilians_at_start == 0:
		return
	var through = 1.0 - float(world.civilians().size()) / _civilians_at_start
	while not _horde.is_empty() and through >= _horde[0].at_progress:
		world.event_spawner.trigger(_horde.pop_front())

func _check_done():
	if not is_active or _mothership_jumping or world.mother_ship == null or not world.civilians().is_empty():
		return
	_mothership_jumping = true
	world.bark(mothership_jump_message)
	world.mother_ship.behavior.head_for(world.wormhole.global_position)
	# Already in the wormhole: it will not enter it again
	if world.wormhole.overlaps_body(world.mother_ship):
		_on_ship_entered_wormhole(world.mother_ship)

func _swallow(ship: Node2D, on_swallowed: Callable):
	var velocity = ship.velocity
	ship.take_out_of_play()
	_swallowing.append({
		"ship": ship,
		"velocity": velocity,
		"start_distance": maxf(ship.global_position.distance_to(world.wormhole.global_position), 60.0),
		"on_swallowed": on_swallowed,
		"time": 0.0,
	})

func _update_swallowing(delta: float):
	var center = world.wormhole.global_position
	for entry in _swallowing.duplicate():
		# Gone while being swallowed: nothing left to move
		if not is_instance_valid(entry.ship):
			_swallowing.erase(entry)
			_trigger_horde()
			_check_done()
			continue
		var ship: Node2D = entry.ship
		var to_center = center - ship.global_position
		var distance = to_center.length()
		var speed = minf(entry.velocity.length() + swallow_acceleration * delta, swallow_max_speed)
		entry.time += delta
		# Reached the center (or circling around it for too long)
		if distance <= maxf(speed * delta, 12.0) or entry.time > SWALLOW_MAX_DURATION:
			_swallowing.erase(entry)
			ship.global_position = center
			entry.on_swallowed.call()
			continue
		var direction = entry.velocity.normalized() if entry.velocity.length() > 1.0 else to_center / distance
		direction = direction.slerp(to_center / distance, 1.0 - exp(-swallow_turn_rate * delta))
		entry.velocity = direction * speed
		ship.global_position += entry.velocity * delta
		ship.rotation = lerp_angle(ship.rotation, direction.angle(), 1.0 - exp(-10.0 * delta))
		ship.scale = Vector2.ONE * clampf(distance / entry.start_distance, SWALLOW_MIN_SCALE, 1.0)
