extends Node2D
class_name Prologue

## Opening cinematic: the bear fleet flees its burning homeworld, the pilot launches
## to shoot down the pursuers, then the whole fleet jumps into a wormhole.
## It ends on the warp screen, which Game picks up to arrive in sector 1.
## Every ship here is a plain sprite moved by tweens, not a gameplay ship.

const GAME_SCENE = "res://Game.tscn"

const EXPLOSION_SCENE = preload("res://explosion/Explosion.tscn")
const WORMHOLE_SCENE = preload("res://environment/wormhole/Wormhole.tscn")
const ENEMY_RIM_MATERIAL = preload("res://materials/EnemyRimMaterial.tres")
const PROJECTILE_TEXTURE = preload("res://player/projectile.png")
const PLANET_TEXTURE = preload("res://background/planete.png")

const MOTHERSHIP_TEXTURE = preload("res://npc/mother-ship/mothership.png")
const MOTHERSHIP_FLAMES = [
	preload("res://npc/mother-ship/mothership_flammes1.png"),
	preload("res://npc/mother-ship/mothership_flammes2.png"),
	preload("res://npc/mother-ship/mothership_flammes3.png"),
	preload("res://npc/mother-ship/mothership_flammes4.png"),
]
const PLAYER_TEXTURE = preload("res://player/vaisseau.png")
const PLAYER_FLAMES = [
	preload("res://player/flames/vaisseau_joueur_flammes_bas1.png"),
	preload("res://player/flames/vaisseau_joueur_flammes_bas2.png"),
	preload("res://player/flames/vaisseau_joueur_flammes_bas3.png"),
]
## [ship texture, flames texture, scale]
const CIVILIANS = [
	[preload("res://npc/civilians/vaisseau_civil_1.png"), preload("res://npc/civilians/vaisseau_civil_1_flammes.png"), 1.5],
	[preload("res://npc/civilians/vaisseau_civil_2.png"), preload("res://npc/civilians/vaisseau_civil_2_flammes.png"), 1.5],
	[preload("res://npc/civilians/vaisseau_civil_3.png"), preload("res://npc/civilians/vaisseau_civil_3_flammes.png"), 1.5],
	[preload("res://npc/civilians/vaisseau_civil_4.png"), preload("res://npc/civilians/vaisseau_civil_4_flammes.png"), 1.5],
	[preload("res://npc/civilians/vaisseau_civil_5.png"), preload("res://npc/civilians/vaisseau_civil_5_flammes.png"), 1.5],
	[preload("res://npc/civilians/vaisseau_transport.png"), preload("res://npc/civilians/vaisseau_transport_flammes.png"), 1.2],
	[preload("res://npc/civilians/vaisseau_soin.png"), preload("res://npc/civilians/vaisseau_soin_flammes.png"), 1.2],
]
const DEFENDER = [preload("res://npc/civilians/vaisseau_defense.png"), preload("res://npc/civilians/vaisseau_defense_flammes.png")]
const ENEMIES = [
	[preload("res://npc/enemies/bad_guy.png"), preload("res://npc/enemies/bad_guy_flammes.png")],
	[preload("res://npc/enemies/bad_guy_2.png"), preload("res://npc/enemies/bad_guy_2_flammes.png")],
	[preload("res://npc/enemies/bad_guy_3.png"), preload("res://npc/enemies/bad_guy_3_flammes.png")],
]

## Civilian ships around the mothership: [position relative to it, index in CIVILIANS]
const FLEET_SLOTS = [
	[Vector2(-200, -110), 0],
	[Vector2(-215, 105), 1],
	[Vector2(-330, -20), 5],
	[Vector2(-120, -175), 2],
	[Vector2(-130, 175), 3],
	[Vector2(-350, -170), 4],
	[Vector2(-360, 150), 6],
	[Vector2(-470, 60), 0],
	[Vector2(-480, -90), 2],
	[Vector2(-580, 0), 1],
]

const COMMANDER = "Commander"
const LINES = [
	"All ships, this is your Commander. Ursa Prime has fallen.",
	"Every bear we could save is aboard. Stay together, and don't look back.",
	"Pilot! Bandits on our tail. Launch, now!",
	"Nice shooting, pilot. Our scouts have opened a rift ahead.",
	"All ships, into the wormhole. Jump!",
]

const FLEET_SPEED = 110.0
const PLANET_BASE_POSITION = Vector2(-250, 60)
## How much the planet follows the camera: the higher, the farther away it looks
const PLANET_PARALLAX = 0.4
const PLANET_SCALE = 1.5
## Radius of the planet disc in its texture, in pixels
const PLANET_RADIUS = 225.0
const PLANET_TINT = Color(1.0, 0.62, 0.58)
const CAMERA_FOLLOW_SPEED = 2.5
const SHAKE_DECAY = 30.0
## Seconds per character for the dialogue typewriter
const TYPE_SPEED = 0.03
const LINE_HOLD = 1.3
const PLAYER_BULLET_COLOR = Color(1, 0.49, 0.9)
const ENEMY_BULLET_COLOR = Color(1, 0.42, 0.48)

## Pilot flight: it accelerates toward its waypoints and slows down when arriving
const PILOT_MAX_SPEED = 480.0
const PILOT_ACCELERATION = 1100.0
const PILOT_ARRIVAL_RADIUS = 170.0
## Distance at which a waypoint is passed and the next one is aimed at
const PILOT_WAYPOINT_RADIUS = 70.0
## Turning behaves like a damped spring, it lags and settles smoothly
const PILOT_TURN_STIFFNESS = 70.0
const PILOT_TURN_DAMPING = 13.0

@onready var background: ParallaxBackground = $ParallaxBackground
@onready var world: Node2D = $World
@onready var camera: Camera2D = $Camera2D
@onready var flash: ColorRect = $CanvasLayer/UI/Flash
@onready var fade: ColorRect = $CanvasLayer/UI/Fade
@onready var dialogue: Control = $CanvasLayer/UI/BottomBar/Dialogue
@onready var speaker_label: Label = %Speaker
@onready var line_label: Label = %Line
@onready var caption: Control = $CanvasLayer/UI/Caption
@onready var place_label: Label = %Place
@onready var subtitle_label: Label = %Subtitle
@onready var level_change = $CanvasLayer/LevelChange
@onready var skip_hint: Label = $CanvasLayer/UI/TopBar/SkipHint

## Set when the prologue hands over to Game in the middle of the warp
static var _warp_pending = false

var _planet: Sprite2D
var _battle: Node2D
var _fleet: Node2D
var _mothership: Node2D
var _civilians: Array[Node2D] = []
var _player: Node2D
var _pursuers: Array[Node2D] = []
var _wormhole: Node2D

## While flying, the pilot follows its route, facing its aim target,
## or where it flies when it has none, or the fleet's heading when idle
var _player_flying = false
var _player_route: Array[Vector2] = []
var _player_aim: Node2D
var _player_velocity = Vector2.ZERO
var _player_angular_velocity = 0.0

var _fleet_speed = 0.0
var _battle_active = true
var _pursuers_firing = false
var _explosion_timer = 0.0
var _dogfighter_timer = 0.0
var _pursuer_fire_timer = 0.0
var _camera_target: Callable
var _zoom_tween: Tween
var _shake = 0.0
var _time = 0.0

## Set once the prologue is skipped or over: every running beat stops at its next wait
var _ending = false
var _leaving = false
var _advance_requested = false

## Whether Game should arrive in sector 1 through the warp screen. Resets the flag.
static func consume_pending_warp() -> bool:
	var pending = _warp_pending
	_warp_pending = false
	return pending

func _ready():
	# The default background has its own planets, they would compete with the homeworld
	background.get_node("Planet").visible = false
	background.get_node("Planet2").visible = false

	_build_planet()
	_build_fleet()

	var opening_shot = Vector2(100, 0)
	camera.position = opening_shot
	camera.zoom = Vector2.ONE * 0.3
	_camera_target = func(): return opening_shot
	_update_planet_position()

	fade.color.a = 1.0
	caption.modulate.a = 0.0
	dialogue.modulate.a = 0.0
	_play()

func _process(delta):
	_time += delta
	if InputMode.is_touch():
		skip_hint.text = "Tap: next   Button: skip"
	_fleet.position.x += _fleet_speed * delta

	camera.position = camera.position.lerp(_camera_target.call(), 1.0 - exp(-CAMERA_FOLLOW_SPEED * delta))
	_shake = move_toward(_shake, 0.0, SHAKE_DECAY * delta)
	camera.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake
	_update_planet_position()

	for hull in get_tree().get_nodes_in_group("prologue_bobbing"):
		hull.position.y = sin(_time * 2.0 + hull.get_meta("phase")) * 3.0

	if _battle_active:
		_update_battle(delta)
	if _pursuers_firing:
		_update_pursuers_fire(delta)
	if _player_flying:
		_fly_player(delta)

func _unhandled_input(event):
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_go_to_game()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("fire"):
		_advance_requested = true

# --- Script of the cinematic ---

func _play():
	# Title over black, the war already rages behind
	place_label.visible_ratio = 0.0
	subtitle_label.modulate.a = 0.0
	caption.modulate.a = 1.0
	create_tween().tween_property(place_label, "visible_ratio", 1.0, 0.8)
	if not await _wait(1.0): return
	create_tween().tween_property(subtitle_label, "modulate:a", 1.0, 0.6)
	if not await _wait(2.4): return

	# The homeworld under fire, the civilians lift off to join the mothership
	var reveal = create_tween().set_parallel()
	reveal.tween_property(caption, "modulate:a", 0.0, 0.8)
	reveal.tween_property(fade, "color:a", 0.0, 1.6)
	reveal.tween_property(self, "_fleet_speed", FLEET_SPEED, 2.0)
	_launch_civilians()
	if not await _wait(1.8): return
	_big_blast()
	_camera_target = func(): return _fleet.position + Vector2(-260, 0)
	if not await _wait(1.8): return
	_big_blast()
	if not await _wait(1.6): return

	# The commander speaks
	_camera_target = func(): return _mothership.global_position + Vector2(-40, 0)
	_zoom_to(0.7, 2.5)
	if not await _say(COMMANDER, LINES[0]): return
	if not await _say(COMMANDER, LINES[1]): return
	_battle_active = false

	# Pursuers catch up with the rear of the fleet
	_spawn_pursuers()
	_camera_target = func(): return _fleet.position + Vector2(-420, 30)
	_zoom_to(0.5, 1.5)
	if not await _wait(1.6): return
	_pursuers_firing = true
	if not await _say(COMMANDER, LINES[2]): return

	# The pilot launches and shoots them down
	_launch_player()
	_camera_target = func(): return _player.global_position + Vector2(-80, 0)
	_zoom_to(0.6, 1.0)
	if not await _wait(0.5): return
	# Loops back toward the pursuers
	_player_route.assign([Vector2(-60, 60), Vector2(-380, 40)])
	if not await _wait(1.3): return
	# Strafing runs: weaves past each pursuer, shooting on the move
	var side = 1.0
	for pursuer in _pursuers.duplicate():
		if not is_instance_valid(pursuer):
			continue
		_player_aim = pursuer
		var run_end = pursuer.position + Vector2(260, side * 110)
		var run_via = (_player.position + run_end) / 2.0 + Vector2(0, -side * 150)
		_player_route.assign([run_via, run_end])
		_volley(pursuer, 5, 0.1)
		if not await _wait(1.0): return
		side = -side
	_player_aim = null
	_pursuers_firing = false
	# Back to its escort position with a wide turn, then it settles facing the way
	_player_route.assign([Vector2(-420, 230), Vector2(-60, 170)])
	_camera_target = func(): return _fleet.position + Vector2(-150, 60)
	_zoom_to(0.55, 1.4)
	if not await _say(COMMANDER, LINES[3]): return

	# The rift opens ahead, everyone jumps in
	_open_wormhole()
	_camera_target = func(): return (_fleet.position + _wormhole.position) / 2.0
	_zoom_to(0.3, 2.0)
	if not await _say(COMMANDER, LINES[4]): return
	create_tween().tween_property(dialogue, "modulate:a", 0.0, 0.3)
	_camera_target = func(): return _wormhole.position + Vector2(-350, 0)
	var jump_duration = _jump_into_wormhole()
	if not await _wait(jump_duration): return
	_go_to_game()

func _go_to_game():
	if _leaving:
		return
	_leaving = true
	_ending = true
	# Texts are shown by Game once the sector is loaded, the screen only covers here
	await level_change.cover_with("", "", 0, "", Color.WHITE)
	_warp_pending = true
	get_tree().change_scene_to_file(GAME_SCENE)

## Waits, frame by frame so that skipping stops right away. False once the prologue ends.
func _wait(duration: float) -> bool:
	var elapsed = 0.0
	while elapsed < duration and not _ending:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
	return not _ending

func _next_frame() -> bool:
	await get_tree().process_frame
	return not _ending

## Types a line, then holds it. Pressing accept completes the line, then skips the hold.
func _say(speaker: String, line: String) -> bool:
	speaker_label.text = speaker
	line_label.text = line
	line_label.visible_ratio = 0.0
	if dialogue.modulate.a < 1.0:
		create_tween().tween_property(dialogue, "modulate:a", 1.0, 0.25)

	_advance_requested = false
	var type_duration = line.length() * TYPE_SPEED
	var elapsed = 0.0
	while elapsed < type_duration and not _advance_requested:
		if not await _next_frame(): return false
		elapsed += get_process_delta_time()
		line_label.visible_ratio = elapsed / type_duration
	line_label.visible_ratio = 1.0

	_advance_requested = false
	var hold = LINE_HOLD + line.length() * 0.02
	elapsed = 0.0
	while elapsed < hold and not _advance_requested:
		if not await _next_frame(): return false
		elapsed += get_process_delta_time()
	_advance_requested = false
	return not _ending

func _zoom_to(zoom: float, duration: float):
	if _zoom_tween:
		_zoom_tween.kill()
	_zoom_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_zoom_tween.tween_property(camera, "zoom", Vector2.ONE * zoom, duration)

# --- Scenery ---

func _build_planet():
	_planet = Sprite2D.new()
	_planet.texture = PLANET_TEXTURE
	_planet.scale = Vector2.ONE * PLANET_SCALE
	_planet.modulate = PLANET_TINT
	_planet.z_index = -10
	world.add_child(_planet)

	# Burning atmosphere around the planet
	var gradient = Gradient.new()
	gradient.set_color(0, Color(1, 0.45, 0.3, 0.8))
	gradient.set_color(1, Color(1, 0.3, 0.45, 0))
	gradient.add_point(0.68, Color(1, 0.4, 0.3, 0.5))
	var glow_texture = GradientTexture2D.new()
	glow_texture.gradient = gradient
	glow_texture.fill = GradientTexture2D.FILL_RADIAL
	glow_texture.fill_from = Vector2(0.5, 0.5)
	glow_texture.fill_to = Vector2(1.0, 0.5)
	glow_texture.width = 256
	glow_texture.height = 256
	var glow = Sprite2D.new()
	glow.texture = glow_texture
	glow.scale = Vector2.ONE * 2.6
	glow.show_behind_parent = true
	_planet.add_child(glow)

	# Dogfights around the planet, far behind the fleet
	_battle = Node2D.new()
	_battle.z_index = -5
	world.add_child(_battle)

func _update_planet_position():
	_planet.position = PLANET_BASE_POSITION + camera.position * PLANET_PARALLAX
	_battle.position = _planet.position

func _update_battle(delta: float):
	_explosion_timer -= delta
	if _explosion_timer <= 0.0:
		_explosion_timer = randf_range(0.12, 0.4)
		_explode(_planet, _random_point_on_planet(), randf_range(0.3, 0.8))

	_dogfighter_timer -= delta
	if _dogfighter_timer <= 0.0:
		_dogfighter_timer = randf_range(0.25, 0.6)
		_spawn_dogfighter()

func _random_point_on_planet() -> Vector2:
	return Vector2.from_angle(randf() * TAU) * PLANET_RADIUS * 0.85 * sqrt(randf())

func _big_blast():
	_explode(_planet, _random_point_on_planet() * 0.6, 2.5)
	_flash(0.35, 0.5)
	_shake = 14.0

## A fighter crossing the planet, shooting, sometimes shot down
func _spawn_dogfighter():
	var is_enemy = randf() < 0.6
	var textures = ENEMIES.pick_random() if is_enemy else DEFENDER
	var ship = _make_ship(textures[0], textures[1], 1.2, is_enemy)
	ship.modulate = Color(0.85, 0.75, 0.85)

	var from = Vector2.from_angle(randf() * TAU) * randf_range(350, 600)
	var to = -from.rotated(randf_range(-0.6, 0.6))
	var duration = randf_range(2.5, 4.0)
	ship.position = from
	ship.rotation = (to - from).angle()
	_battle.add_child(ship)

	var move = ship.create_tween()
	move.tween_property(ship, "position", to, duration)
	move.tween_callback(ship.queue_free)

	var color = ENEMY_BULLET_COLOR if is_enemy else PLAYER_BULLET_COLOR
	var shots = ship.create_tween().set_loops(int(duration / 0.3))
	shots.tween_interval(0.3)
	shots.tween_callback(func(): _fire(_battle, ship.position, ship.rotation, color, 500.0, 0.5))

	if randf() < 0.35:
		var death = ship.create_tween()
		death.tween_interval(duration * randf_range(0.3, 0.7))
		death.tween_callback(func():
			_explode(_battle, ship.position, 0.7)
			ship.queue_free())

# --- Fleet ---

func _build_fleet():
	_fleet = Node2D.new()
	_fleet.position = Vector2(420, -20)
	_fleet.z_index = 1
	world.add_child(_fleet)

	_mothership = _make_ship(MOTHERSHIP_TEXTURE, _animated(MOTHERSHIP_FLAMES), 2.0)
	_fleet.add_child(_mothership)

	for slot in FLEET_SLOTS:
		var textures = CIVILIANS[slot[1]]
		var ship = _make_ship(textures[0], textures[1], textures[2])
		ship.position = slot[0]
		ship.visible = false
		_fleet.add_child(ship)
		_civilians.append(ship)

## The civilians take off from the planet, one after the other, to their place in the fleet
func _launch_civilians():
	for i in _civilians.size():
		var ship = _civilians[i]
		var slot = ship.position
		var takeoff = ship.create_tween()
		takeoff.tween_interval(i * 0.18)
		takeoff.tween_callback(func():
			var start = _planet.global_position + Vector2.from_angle(randf_range(-1.0, 1.0)) * PLANET_RADIUS * PLANET_SCALE * 0.9
			ship.position = start - _fleet.global_position
			ship.rotation = (slot - ship.position).angle()
			ship.scale = Vector2.ONE * 0.3
			ship.visible = true)
		takeoff.tween_property(ship, "position", slot, 2.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		takeoff.parallel().tween_property(ship, "scale", Vector2.ONE, 1.4)
		takeoff.parallel().tween_property(ship, "rotation", 0.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _spawn_pursuers():
	for i in 3:
		var textures = ENEMIES[i]
		var ship = _make_ship(textures[0], textures[1], 1.5, true)
		ship.position = Vector2(-1150 - i * 60, -130 + i * 130)
		_fleet.add_child(ship)
		_pursuers.append(ship)
		var approach = ship.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		approach.tween_property(ship, "position", Vector2(-720 - i * 30, -130 + i * 130), 2.0)
		approach.tween_property(ship, "position", Vector2(-660 - i * 30, -110 + i * 110), 4.0)

func _update_pursuers_fire(delta: float):
	_pursuer_fire_timer -= delta
	if _pursuer_fire_timer > 0.0:
		return
	_pursuer_fire_timer = randf_range(0.25, 0.5)

	var shooters = _pursuers.filter(func(ship): return is_instance_valid(ship))
	if shooters.is_empty():
		return
	var shooter = shooters.pick_random()
	# Aim at the rear of the fleet, missing now and then
	var target = _civilians.slice(-4).pick_random()
	var aim = target.position + Vector2(randf_range(-30, 30), randf_range(-30, 30))
	var hits = randf() < 0.6
	if not hits:
		aim += Vector2(randf_range(-80, 80), randf_range(60, 120) * signf(randf() - 0.5))
	_shoot_at(_fleet, shooter.position, aim, ENEMY_BULLET_COLOR, 0.5, func():
		if hits:
			_hit(target)
			_explode(_fleet, aim, 0.3))

## The pilot leaves the mothership's hangar
func _launch_player():
	_player = _make_ship(PLAYER_TEXTURE, _animated(PLAYER_FLAMES), 1.5)
	_player.position = Vector2(30, 0)
	_player.scale = Vector2.ONE * 0.4
	_player.z_index = -1
	_fleet.add_child(_player)

	# Ejected from the hangar, then it brakes on its own
	_player_velocity = Vector2(80, 520)
	_player_angular_velocity = 0.0
	_player_route.assign([Vector2(90, 200)])
	_player_flying = true

	var launch = _player.create_tween()
	launch.tween_property(_player, "scale", Vector2.ONE, 0.5)
	launch.tween_callback(func():
		_player.z_index = 1
		_shake = 8.0)

## Moves the pilot along its route with inertia: limited acceleration,
## braking when reaching the last waypoint, turning like a damped spring
func _fly_player(delta: float):
	var desired_velocity = Vector2.ZERO
	if not _player_route.is_empty():
		var to_waypoint = _player_route[0] - _player.position
		if _player_route.size() > 1 and to_waypoint.length() < PILOT_WAYPOINT_RADIUS:
			_player_route.pop_front()
			to_waypoint = _player_route[0] - _player.position
		var speed = PILOT_MAX_SPEED
		if _player_route.size() == 1:
			speed *= clampf(to_waypoint.length() / PILOT_ARRIVAL_RADIUS, 0.0, 1.0)
		desired_velocity = to_waypoint.normalized() * speed
	_player_velocity += (desired_velocity - _player_velocity).limit_length(PILOT_ACCELERATION * delta)
	_player.position += _player_velocity * delta

	var desired_rotation = 0.0
	if is_instance_valid(_player_aim):
		desired_rotation = (_player_aim.position - _player.position).angle()
	elif _player_velocity.length() > 60.0:
		desired_rotation = _player_velocity.angle()
	var turn = wrapf(desired_rotation - _player.rotation, -PI, PI)
	_player_angular_velocity += (turn * PILOT_TURN_STIFFNESS - _player_angular_velocity * PILOT_TURN_DAMPING) * delta
	_player.rotation += _player_angular_velocity * delta

## A burst of shots at a pursuer, the last one destroys it
func _volley(pursuer: Node2D, shots: int, interval: float):
	var volley = _player.create_tween()
	volley.tween_interval(0.15)
	for i in shots:
		var last = i == shots - 1
		volley.tween_callback(func():
			if not is_instance_valid(pursuer):
				return
			_recoil(_player)
			_shake = maxf(_shake, 2.5)
			_shoot_at(_fleet, _player.position, pursuer.position, PLAYER_BULLET_COLOR, 0.2, func():
				if not is_instance_valid(pursuer):
					return
				if last:
					_destroy_pursuer(pursuer)
				else:
					_hit(pursuer)))
		volley.tween_interval(interval)

## Small kick backward of the hull on each shot
func _recoil(ship: Node2D):
	var hull = ship.get_child(0)
	hull.position.x = -5.0
	hull.create_tween().tween_property(hull, "position:x", 0.0, 0.08)

func _destroy_pursuer(pursuer: Node2D):
	_explode(_fleet, pursuer.position, 1.2)
	_flash(0.2, 0.3)
	_shake = 10.0
	_pursuers.erase(pursuer)
	pursuer.queue_free()

func _open_wormhole():
	_wormhole = WORMHOLE_SCENE.instantiate()
	_wormhole.position = _fleet.position + Vector2(1150, -20)
	_wormhole.scale = Vector2.ZERO
	world.add_child(_wormhole)
	_wormhole.create_tween().tween_property(_wormhole, "scale", Vector2.ONE, 1.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shake = 6.0

## Every ship gets sucked into the wormhole, front ones first, the pilot last.
## Returns how long it takes.
func _jump_into_wormhole() -> float:
	var ships = _civilians.duplicate()
	ships.append(_mothership)
	ships.sort_custom(func(a, b): return a.position.x > b.position.x)
	ships.append(_player)

	var suck_duration = 1.1
	var last_delay = 0.0
	for i in ships.size():
		var ship = ships[i]
		var delay = i * 0.12 + (0.5 if ship == _player else 0.0)
		last_delay = delay
		var jump = ship.create_tween()
		jump.tween_interval(delay)
		jump.tween_callback(func():
			if ship == _player:
				_player_flying = false
			ship.reparent(world)
			ship.rotation = _turn_angle(ship, (_wormhole.position - ship.position).angle()))
		jump.tween_property(ship, "position", _wormhole.position, suck_duration).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		jump.parallel().tween_property(ship, "scale", Vector2.ONE * 0.05, suck_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		jump.tween_callback(func():
			_flash(0.12, 0.25)
			ship.queue_free())
	return last_delay + suck_duration + 0.2

# --- Helpers ---

## A ship sprite heading right, with its flames, bobbing slightly
func _make_ship(texture: Texture2D, flames: Texture2D, ship_scale: float, is_enemy := false) -> Node2D:
	var ship = Node2D.new()
	var hull = Node2D.new()
	hull.add_to_group("prologue_bobbing")
	hull.set_meta("phase", randf() * TAU)
	ship.add_child(hull)

	var body = Sprite2D.new()
	body.texture = texture
	body.rotation = PI / 2
	body.scale = Vector2.ONE * ship_scale
	if is_enemy:
		body.material = ENEMY_RIM_MATERIAL
	hull.add_child(body)

	if flames:
		var flames_sprite = Sprite2D.new()
		flames_sprite.texture = flames
		flames_sprite.rotation = PI / 2
		flames_sprite.scale = Vector2.ONE * ship_scale
		hull.add_child(flames_sprite)
	return ship

func _animated(frames: Array) -> AnimatedTexture:
	var texture = AnimatedTexture.new()
	texture.frames = frames.size()
	texture.speed_scale = 6.0
	for i in frames.size():
		texture.set_frame_texture(i, frames[i])
	return texture

## The rotation closest to the current one that points toward the given angle
func _turn_angle(node: Node2D, angle: float) -> float:
	return node.rotation + wrapf(angle - node.rotation, -PI, PI)

## The projectile sprite points up, it is turned to point where it flies
func _make_bullet(parent: Node2D, from: Vector2, angle: float, color: Color) -> Sprite2D:
	var bullet = Sprite2D.new()
	bullet.texture = PROJECTILE_TEXTURE
	bullet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	bullet.scale = Vector2.ONE * 0.52
	bullet.modulate = color
	bullet.position = from
	bullet.rotation = angle + PI / 2
	parent.add_child(bullet)
	return bullet

func _fire(parent: Node2D, from: Vector2, angle: float, color: Color, speed: float, lifetime: float):
	var bullet = _make_bullet(parent, from, angle, color)
	var flight = bullet.create_tween()
	flight.tween_property(bullet, "position", from + Vector2.from_angle(angle) * speed * lifetime, lifetime)
	flight.tween_callback(bullet.queue_free)

func _shoot_at(parent: Node2D, from: Vector2, to: Vector2, color: Color, duration: float, on_arrival: Callable):
	var bullet = _make_bullet(parent, from, (to - from).angle(), color)
	var flight = bullet.create_tween()
	flight.tween_property(bullet, "position", to, duration)
	flight.tween_callback(on_arrival)
	flight.tween_callback(bullet.queue_free)

func _explode(parent: Node2D, at: Vector2, explosion_scale: float):
	var explosion = EXPLOSION_SCENE.instantiate()
	explosion.position = at
	explosion.scale = Vector2.ONE * explosion_scale
	parent.add_child(explosion)

## Brief white flash on a ship that gets hit
func _hit(ship: Node2D):
	ship.modulate = Color(3, 3, 3)
	ship.create_tween().tween_property(ship, "modulate", Color.WHITE, 0.2)

func _flash(intensity: float, duration: float):
	flash.color.a = intensity
	create_tween().tween_property(flash, "color:a", 0.0, duration)
