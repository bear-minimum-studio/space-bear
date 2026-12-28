extends TestCase

## The count of the civilians, and the ending that depends on it

const RECORD_PATH = "user://test_records.cfg"

var game: Node2D

func before_each():
	FlockResources.reset()
	game = load("res://game/Game.tscn").instantiate()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	game.keep_record = false
	add_child(game)
	await Events.game_ready

func after_each():
	get_tree().paused = false
	Engine.time_scale = 1.0
	game.free()
	WorldReference.current_world = null
	FlockResources.reset()
	if FileAccess.file_exists(RECORD_PATH):
		DirAccess.remove_absolute(RECORD_PATH)

func _shown() -> String:
	return game.civilians_left.amount.text

func _kill(ship: Node2D):
	ship.get_node("HealthSystem").on_hit(100000)

func test_the_mothership_does_not_count():
	assert_eq(game.world.mother_ship.number_of_passengers, 0)

func test_the_count_goes_up_with_each_rescue():
	var regroup = game.world.regroup
	var count = game._count_civilians()
	assert_eq(_shown(), str(count), "no total: more civilians can be found later")
	var ship = regroup.stranded()[0]
	regroup.rescue(ship)
	assert_eq(_shown(), str(count + ship.number_of_passengers))
	assert_eq(game.civilians_left.recent_change.label.text, "+%d" % ship.number_of_passengers)

func test_ships_lost_in_the_same_frame_all_count():
	var in_fleet = game._count_civilians()
	var lost = 0
	for ship in game.world.civilians().slice(0, 3):
		lost += ship.number_of_passengers
		_kill(ship)
	assert_eq(_shown(), str(in_fleet - lost))
	assert_eq(game.civilians_left.recent_change.label.text, "-%d" % lost)
	assert_eq(game._civilians_lost, lost)
	await next_frame()

func test_losing_every_civilian_is_not_a_game_over():
	for ship in game.world.civilians():
		_kill(ship)
	await next_frame()
	assert_eq(_shown(), "0")
	assert_false(game.game_over.visible)

## Everyone met on the way is in the summary: saved, lost, or left behind
func test_the_end_tells_what_became_of_everyone():
	var regroup = game.world.regroup
	var out_there = 0
	for ship in regroup.stranded() + regroup.get_node("Latecomers").get_children():
		out_there += ship.number_of_passengers
	var in_fleet = game._count_civilians()
	var victim = game.world.civilians()[0]
	var lost = victim.number_of_passengers
	_kill(victim)
	await next_frame()
	game.current_world = game.worlds.size() - 1
	# Straight to the end screen: see test_homecoming.gd for what comes before it
	game.homecoming = null
	await game._level_change()
	assert_true(game.level_end.visible)
	assert_eq(game.level_end.saved_label.text,
		"%d civilians saved, %d lost, %d left behind" % [in_fleet - lost, lost, out_there])
	assert_eq(game.level_end.seats.get_child_count(), in_fleet + out_there)

func test_no_need_to_talk_about_losses_without_any():
	game.level_end.show_result(46, 0, 0, 0)
	assert_eq(game.level_end.saved_label.text, "46 civilians saved")

func test_the_ending_depends_on_the_civilians_saved():
	var titles = [46, 45, 20, 1, 0].map(func(saved): return game.level_end.ending_for(saved, 46).title)
	assert_eq(titles, ["No one left behind", "A new home", "The survivors", "A handful of bears", "An empty sky"])

func test_the_end_compares_with_the_record():
	var level_end = game.level_end
	level_end.show_result(30, 16, 0, 20)
	assert_eq(level_end.record_label.text, "New record!")
	level_end.show_result(20, 26, 0, 30)
	assert_eq(level_end.record_label.text, "Best: 30")

func test_only_a_better_run_beats_the_record():
	assert_eq(CiviliansRecord.best(RECORD_PATH), 0)
	CiviliansRecord.submit(30, RECORD_PATH)
	CiviliansRecord.submit(12, RECORD_PATH)
	assert_eq(CiviliansRecord.best(RECORD_PATH), 30)

func test_the_end_lights_up_one_bear_for_each_civilian_saved():
	var level_end = game.level_end
	level_end.show_result(38, 5, 3, 0)
	level_end.count_progress = 1.0
	var seats = level_end.seats.get_children()
	assert_eq(seats.size(), 46)
	assert_eq(seats.filter(func(seat): return seat.modulate == Color.WHITE).size(), 38)

func test_the_game_over_tells_what_happened():
	game.game_over.show_defeat(GameOver.Reasons.MOTHERSHIP_DIED, 3, 31)
	assert_true(game.game_over.visible)
	assert_eq(game.game_over.title.text, game.game_over.mothership_title)
	assert_eq(game.game_over.fate.text, "Sector 3  -  31 civilians left on their own")

func test_nobody_is_left_to_mourn_the_mothership():
	game.game_over.show_defeat(GameOver.Reasons.MOTHERSHIP_DIED, 3, 0)
	assert_eq(game.game_over.speaker.text, game.game_over.silence_speaker)

func test_nothing_of_the_fight_covers_the_game_over():
	game.world.player.get_node("HealthSystem").on_hit(100000)
	await next_frame()
	assert_true(game.game_over.visible)
	assert_true(game.get_node("CanvasLayer/HurtIndicator").get_index() < game.game_over.get_index())
	assert_false(game.get_node("CanvasLayer/HUD").visible)

func test_the_bears_fit_whatever_their_number():
	var level_end = game.level_end
	for total in [0, 1, 46, 47, 100, 176, 177, 500, 5000]:
		level_end.show_result(total, 0, 0, 0)
		level_end.count_progress = 1.0
		await next_frame()
		await next_frame()
		var area: Rect2 = level_end.seats.get_global_rect().grow(0.5)
		assert_true(area.size.x <= level_end.seats_area.x + 1.0 and area.size.y <= level_end.seats_area.y + 1.0,
			"%d civilians take %s" % [total, area.size])
		for seat in level_end.seats.get_children():
			if not area.encloses(seat.get_global_rect()):
				fail("%d civilians: a bear is out of its place" % total)
				break

func test_the_losses_show_even_in_a_crowd():
	var level_end = game.level_end
	for saved in [4999, 1, 0]:
		level_end.show_result(saved, 5000 - saved, 0, 0)
		level_end.count_progress = 1.0
		var bears = level_end.seats.get_children()
		var lit = bears.filter(func(seat): return seat.modulate == Color.WHITE).size()
		assert_true(lit < bears.size(), "%d saved: someone is missing" % saved)
		assert_eq(lit > 0, saved > 0, "%d saved: someone is left" % saved)

func test_the_end_screen_starts_covered():
	var level_end = game.level_end
	level_end.show_result(38, 5, 3, 0)
	# Right away: a frame can be drawn before the animation is processed
	assert_almost_eq(level_end.get_node("Fade").color.a, 1.0, 0.01, "nothing shows before the fade in")
	assert_almost_eq(level_end.title.modulate.a, 0.0, 0.01, "the title comes later")
	assert_false(level_end.get_node("RestartHint").visible)
