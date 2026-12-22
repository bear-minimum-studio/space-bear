extends Node2D
class_name Prologue

## Opening cinematic: the bear fleet flees its burning homeworld, the pilot launches
## to shoot down the pursuers, then the whole fleet jumps into a wormhole.
## It ends on the warp screen, which Game picks up to arrive in sector 1.
##
## The choreography lives in the scene: ships, camera shots, dialogue lines and
## effects are keyed in the AnimationPlayer's "prologue" animation, the pilot flies
## along PilotPath. The fleet stays put while the scenery scrolls by, so that every
## ship can be keyed in place. This script only does what an animation cannot:
## typing the lines and waiting for the player to read them, skipping, random
## gunfire, and the fleet's travel through the scenery.

const GAME_SCENE = "res://game/Game.tscn"

## Where the homeworld would be with the camera at the fleet's center
const HOMEWORLD_BASE_POSITION = Vector2(-502, 72)
## How much the homeworld follows the camera: the higher, the farther away it looks
const HOMEWORLD_PARALLAX = 0.4
## Seconds per character for the dialogue typewriter
const TYPE_SPEED = 0.03
## How long a typed line stays before the next one: this plus a bit per character
const LINE_HOLD = 1.3
const LINE_HOLD_PER_CHARACTER = 0.02
## Speed of the animation when the player skips the end of a line
const FAST_FORWARD_SPEED = 6.0
## How long the pilot's shots take to reach their target
const PILOT_SHOT_DURATION = 0.2
const PURSUER_SHOT_SPEED = 700.0
const PURSUER_SHOT_RANGE = 1400.0
const PURSUER_MISS_CHANCE = 0.4

## Speed of the fleet through the scenery, keyed by the animation
@export var fleet_speed = 0.0
## Whether the pursuers shoot at the fleet, keyed by the animation
@export var pursuers_firing = false

@onready var background: ParallaxBackground = $ParallaxBackground
@onready var homeworld: Node2D = $World/Homeworld
@onready var fleet: Node2D = $World/Fleet
@onready var mothership: CinematicShip = $World/Fleet/Mothership
@onready var civilians: Node2D = $World/Fleet/Civilians
@onready var pursuers: Node2D = $World/Fleet/Pursuers
@onready var pilot: CinematicShip = %Pilot
@onready var camera: CinematicCamera = $Camera2D
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var flash_rect: ColorRect = $CanvasLayer/UI/Flash
@onready var dialogue: Control = $CanvasLayer/UI/BottomBar/Dialogue
@onready var speaker_label: Label = %Speaker
@onready var line_label: Label = %Line
@onready var level_change = $CanvasLayer/LevelChange
@onready var skip_hint: Label = $CanvasLayer/UI/TopBar/SkipHint

## Set when the prologue hands over to Game in the middle of the warp
static var _warp_pending = false

var _travel = 0.0
var _pursuer_fire_timer = 0.0
var _leaving = false

## The line being shown: done once read, or skipped by the player
var _line_id = 0
var _line_done = true
var _advance_requested = false
## The animation stopped on wait_line until the line is done
var _waiting_for_line = false

## Whether Game should arrive in sector 1 through the warp screen. Resets the flag.
static func consume_pending_warp() -> bool:
	var pending = _warp_pending
	_warp_pending = false
	return pending

func _ready():
	# Loaded in the background while the prologue plays: loading it on the warp would freeze the wormhole
	ResourceLoader.load_threaded_request(GAME_SCENE)

func _process(delta):
	if InputMode.is_touch():
		skip_hint.text = "Tap: next   Button: skip"

	_travel += fleet_speed * delta
	background.scroll_base_offset.x = -_travel
	homeworld.position = HOMEWORLD_BASE_POSITION + camera.position * HOMEWORLD_PARALLAX \
		- Vector2(_travel * (1.0 - HOMEWORLD_PARALLAX), 0)

	if pursuers_firing:
		_update_pursuers_fire(delta)

func _unhandled_input(event):
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		go_to_game()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("fire"):
		_advance_requested = true

# --- Called by the animation ---

## Types a line, then holds it. Pressing accept completes the line, then skips the hold.
func say(speaker: String, line: String):
	speaker_label.text = speaker
	line_label.text = line
	line_label.visible_ratio = 0.0
	if dialogue.modulate.a < 1.0:
		create_tween().tween_property(dialogue, "modulate:a", 1.0, 0.25)
	_line_id += 1
	_line_done = false
	_advance_requested = false
	_play_line(_line_id, line.length())

## Keyed where the current line should be over: the animation waits there for the player
## to finish reading it
func wait_line():
	animation_player.speed_scale = 1.0
	if not _line_done:
		_waiting_for_line = true
		animation_player.pause()

func hide_dialogue():
	create_tween().tween_property(dialogue, "modulate:a", 0.0, 0.3)

func big_blast():
	homeworld.big_explosion()
	flash(0.35, 0.5)
	camera.shake(14.0)

func flash(intensity: float, duration: float):
	flash_rect.color.a = intensity
	create_tween().tween_property(flash_rect, "color:a", 0.0, duration)

## The pilot fires a burst at a pursuer, the last shot destroys it
func volley(pursuer_path: NodePath):
	var pursuer: CinematicShip = get_node(pursuer_path)
	var shots = 5
	var burst = create_tween()
	burst.tween_interval(0.15)
	for i in shots:
		var last = i == shots - 1
		burst.tween_callback(func():
			if not pursuer.visible:
				return
			pilot.recoil()
			camera.shake(2.5)
			var from = fleet.to_local(pilot.global_position)
			var path = pursuer.position - from
			var targets: Array[CinematicShip] = [pursuer]
			var bullet = CinematicFx.shoot(fleet, from, path.angle(), CinematicFx.PLAYER_BULLET_COLOR,
				path.length() / PILOT_SHOT_DURATION, path.length() * 1.5, targets)
			if last:
				bullet.struck.connect(_destroy))
		burst.tween_interval(0.1)

func go_to_game():
	if _leaving:
		return
	_leaving = true
	# Texts are shown by Game once the sector is loaded, the screen only covers here
	await level_change.cover_with("", "", 0, "", Color.WHITE)
	_warp_pending = true
	# Game is added before the prologue leaves: its warp screen covers the screen right away.
	# change_scene_to_file would leave a frame with no scene at all, an empty screen between the two.
	var game = (ResourceLoader.load_threaded_get(GAME_SCENE) as PackedScene).instantiate()
	var tree = get_tree()
	tree.root.add_child(game)
	tree.current_scene = game
	queue_free()

# --- Helpers ---

func _play_line(id: int, length: int):
	var type_duration = length * TYPE_SPEED
	var elapsed = 0.0
	while elapsed < type_duration and not _advance_requested:
		await get_tree().process_frame
		if id != _line_id or _leaving:
			return
		elapsed += get_process_delta_time()
		line_label.visible_ratio = elapsed / type_duration
	line_label.visible_ratio = 1.0

	_advance_requested = false
	var hold = LINE_HOLD + length * LINE_HOLD_PER_CHARACTER
	elapsed = 0.0
	while elapsed < hold and not _advance_requested:
		await get_tree().process_frame
		if id != _line_id or _leaving:
			return
		elapsed += get_process_delta_time()
	_advance_requested = false

	_line_done = true
	if _waiting_for_line:
		_waiting_for_line = false
		animation_player.play()
	else:
		# Read before its time: hurry to where the next beat starts
		animation_player.speed_scale = FAST_FORWARD_SPEED

## The pursuers shoot at the rear of the fleet. The shots that miss their target fly on,
## and blow up on any other ship in their way.
func _update_pursuers_fire(delta: float):
	_pursuer_fire_timer -= delta
	if _pursuer_fire_timer > 0.0:
		return
	_pursuer_fire_timer = randf_range(0.25, 0.5)

	var shooters = pursuers.get_children().filter(func(ship): return ship.visible)
	if shooters.is_empty():
		return
	var shooter: CinematicShip = shooters.pick_random()
	var target: CinematicShip = civilians.get_children().slice(-4).pick_random()
	var aim = target.position + Vector2(0, randf_range(-10, 10))
	if randf() < PURSUER_MISS_CHANCE:
		aim.y += randf_range(60, 120) * signf(randf() - 0.5)
	var targets: Array[CinematicShip] = [mothership, pilot]
	targets.append_array(civilians.get_children())
	CinematicFx.shoot(fleet, shooter.position, (aim - shooter.position).angle(), CinematicFx.ENEMY_BULLET_COLOR,
		PURSUER_SHOT_SPEED, PURSUER_SHOT_RANGE, targets)

func _destroy(pursuer: CinematicShip):
	CinematicFx.explode(fleet, pursuer.position, 1.2)
	flash(0.2, 0.3)
	camera.shake(10.0)
	pursuer.visible = false
