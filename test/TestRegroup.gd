extends Node

## Test scene for the first sector, where the pilot brings the scattered fleet back.
## Plays the real game, with an autopilot that flies the pilot from one stranded ship to the next.
## Keys: A = autopilot on/off (off: fly yourself), G = gather everyone right away, in place,
## R = start over.
## Also handy to record: godot --path . res://test/TestRegroup.tscn --write-movie out/f.png --fixed-fps 10

## Speed of the pilot when the autopilot flies it
const AUTOPILOT_SPEED = 900.0
## Once every ship is back, where the autopilot parks the pilot to watch the formation: from the mothership
const WATCH_OFFSET = Vector2(-450, 250)

var game: Node2D
var _autopilot = true

func _ready():
	Events.ship_rescued.connect(_on_ship_rescued)
	_start()

func _start():
	FlockResources.reset()
	game = load("res://game/Game.tscn").instantiate()
	add_child(game)
	await Events.game_ready
	var regroup: FleetRegroup = game.world.regroup
	regroup.fleet_regrouped.connect(func(): print("[frame %d] Fleet regrouped, setting off" % Engine.get_physics_frames()))

func _on_ship_rescued(_ship):
	var regroup: FleetRegroup = game.world.regroup
	var found = regroup.stranded_count() - regroup.stranded().size()
	print("[frame %d] Joined: %d/%d stranded found" % [Engine.get_physics_frames(), found, regroup.stranded_count()])

func _physics_process(delta):
	if not _autopilot or game == null or game.world == null or game.world.regroup == null:
		return
	var world: AbstractWorld = game.world
	var player: Player = world.player
	if not player.controls_enabled:
		return
	var stranded = world.regroup.stranded()
	var target = world.mother_ship.global_position + WATCH_OFFSET
	if not stranded.is_empty():
		target = Helpers.find_nearest_node(player, stranded).global_position
	player.freeze = true
	player.global_position = player.global_position.move_toward(target, AUTOPILOT_SPEED * delta)
	if player.global_position.distance_to(target) > 1.0:
		player.rotation = (target - player.global_position).angle()

## Every stranded ship joins and is put right at its place
func _gather_everyone():
	var world: AbstractWorld = game.world
	if world.regroup == null:
		return
	for ship in world.regroup.stranded():
		world.regroup.rescue(ship)
	for ship in world.flock.get_children():
		if ship != world.mother_ship:
			ship.global_position = ship.behavior.target_position

func _unhandled_input(event):
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_A:
			_autopilot = not _autopilot
			if not _autopilot and game.world != null:
				game.world.player.freeze = false
			print("Autopilot ", "on" if _autopilot else "off")
		KEY_G:
			_gather_everyone()
		KEY_R:
			game.free()
			WorldReference.current_world = null
			get_tree().paused = false
			Engine.time_scale = 1.0
			_start()
