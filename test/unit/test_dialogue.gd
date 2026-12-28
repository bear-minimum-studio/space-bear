extends TestCase

## The dialogues stop the game and show who speaks; what is said in the action stays in short bubbles

## What is said while the player is busy must be read at a glance
const LONGEST_BARK = 52

var game: Node2D
var world: AbstractWorld
var dialogue: Dialogue

func _start(scene := "res://test/sectors/Sector4.tscn"):
	FlockResources.reset()
	game = load(scene).instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	await Events.game_ready
	world = game.world
	dialogue = game.get_node("CanvasLayer/Dialogue")
	Dialogue.enabled = true

func after_each():
	Dialogue.enabled = false
	for action in ["fire", "upgrade", "pause"]:
		Input.action_release(action)
	get_tree().paused = false
	Engine.time_scale = 1.0
	if game != null:
		game.free()
	game = null
	WorldReference.current_world = null
	FlockResources.reset()

func _wait(seconds: float):
	await get_tree().create_timer(seconds).timeout

func _press(action: String):
	for pressed in [true, false]:
		var event = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		Input.parse_input_event(event)
		await next_frame()
		await next_frame()

func test_a_dialogue_stops_the_game_until_it_is_read():
	await _start()
	var fleet = world.mother_ship.global_position
	Events.dialogue.emit("Hello, pilot.\n\n[Survivor] Help!")
	assert_true(get_tree().paused)
	assert_true(Events.dialogue_open)
	await _wait(1.5)
	assert_true(dialogue.visible)
	assert_eq(dialogue.speaker_label.text, "Commander")
	assert_almost_eq(dialogue.line_label.visible_ratio, 1.0)
	assert_true(world.mother_ship.global_position.distance_to(fleet) < 5.0, "nothing moves")
	assert_almost_eq(game.get_node("CanvasLayer/HUD").modulate.a, 0.0, 0.01, "the HUD is out of the way")

	await _press("fire")
	assert_eq(dialogue.speaker_label.text, "Survivor")
	await _press("upgrade")
	assert_almost_eq(dialogue.line_label.visible_ratio, 1.0, 0.001, "completed first")
	assert_true(get_tree().paused)
	await _press("upgrade")
	await _wait(0.5)
	assert_false(get_tree().paused, "the game goes on")
	assert_false(Events.dialogue_open)
	assert_false(dialogue.visible)
	assert_almost_eq(game.get_node("CanvasLayer/HUD").modulate.a, 1.0, 0.01)
	assert_almost_eq(world.camera.zoom.x, world.camera.initial_zoom.x, 0.001, "back on the pilot")
	assert_almost_eq(world.camera.focus_offset.length(), 0.0, 1.0)

func test_the_camera_goes_to_the_one_who_speaks():
	await _start()
	Events.dialogue.emit("Hello, pilot.\n\n[Survivor] Help!")
	await _wait(1.5)
	_assert_on_screen(world.mother_ship)
	dialogue.advance()
	await _wait(1.5)
	_assert_on_screen(world.speaker("Survivor"))
	assert_true(world.speaker("Survivor").is_in_group(Groups.STRANDED))

func _assert_on_screen(ship: Node2D):
	var place = ship.get_global_transform_with_canvas().origin / ship.get_viewport_rect().size
	assert_true(place.distance_to(world.camera.speaker_screen_place) < 0.05, "%s is at %s" % [ship.name, place])

func test_pause_skips_the_whole_dialogue():
	await _start()
	Events.dialogue.emit("One.\n\nTwo.\n\nThree.")
	await _wait(0.5)
	await _press("pause")
	await _wait(0.5)
	assert_false(get_tree().paused)
	assert_false(Events.dialogue_open)
	assert_false(game.pause_menu.visible, "it is not the pause menu")

## The player may be shooting when it opens
func test_a_dialogue_is_not_skipped_by_accident():
	await _start()
	Events.dialogue.emit("Hello, pilot.")
	await _press("fire")
	await _press("fire")
	assert_true(dialogue.line_label.visible_ratio < 1.0)
	assert_true(get_tree().paused)

func test_the_sector_starts_with_the_ships_to_save():
	await _start()
	world.started = false
	world.start_sector()
	assert_true(get_tree().paused)
	assert_true(world.intro_pending, "the objectives wait")
	await _press("pause")
	await _wait(0.5)
	assert_false(world.intro_pending)

func test_the_ready_made_intros():
	var pool: DialoguePool = load("res://world/castaways/PlanetIntros.tres")
	assert_true(pool.dialogues.size() >= 3)
	assert_ne(pool.pick(), pool.pick(), "not the same one twice in a row")
	for text in pool.dialogues:
		assert_true("{side}" in text, "it tells where they are: %s" % text)
		assert_true("[Survivor]" in text, "they speak: %s" % text)

func test_the_intro_tells_the_right_side():
	await _start("res://test/sectors/Sector4.tscn")
	assert_true(" port" in world.get_node("Castaways").intro())
	game.free()
	await _start("res://test/sectors/Sector6.tscn")
	var castaways = world.get_node("Castaways")
	assert_eq(castaways.intro(), "", "nobody introduces these ones")
	castaways.intros = load("res://world/castaways/PlanetIntros.tres")
	assert_true(" starboard" in castaways.intro())

func test_barks_wait_for_their_turn_and_never_stop_the_game():
	await _start()
	for bubble in get_tree().get_nodes_in_group(SpeechBubble.GROUP):
		bubble.free()
	world._barks.clear()
	for text in ["One", "Two", "Three", "Four"]:
		world.bark(text)
	assert_false(get_tree().paused)
	var bubble = world.mother_ship.get_node("UI/SpeechBubble")
	assert_eq(bubble.text, "One")
	bubble.free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_eq(world.mother_ship.get_node("UI/SpeechBubble").text, "Three", "the oldest alert waiting is dropped")

func test_what_is_said_in_the_action_is_short():
	game = load("res://game/Game.tscn").instantiate()
	var scenes = game.worlds.duplicate()
	for scene in scenes:
		var sector = scene.instantiate()
		var evacuation = sector.get_node("Evacuation")
		var barks = (sector.events + evacuation.horde + [evacuation.wave]).filter(func(event): return event != null) \
			.map(func(event): return event.message)
		barks.append_array([sector.rift_open_message, evacuation.guard_announcement, evacuation.mothership_jump_message])
		if sector.has_node("Regroup"):
			barks.append_array([sector.get_node("Regroup").latecomers_message, sector.get_node("Regroup").set_off_message])
		for bark in barks:
			assert_true(bark.length() <= LONGEST_BARK and not "\n" in bark, "%s: %s" % [scene.resource_path.get_file(), bark])
		sector.free()
