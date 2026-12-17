extends TestCase

## Objectives showing up one step at a time

var sector_info: Node
var world: AbstractWorld
var completed = false

func before_each():
	sector_info = load("res://hud/SectorInfo/SectorInfo.tscn").instantiate()
	add_child(sector_info)
	# Only read for its settings: kept out of the tree, so it needs no sector content
	world = AbstractWorld.new()
	completed = false
	Events.sector_objectives_completed.connect(_on_completed)

func after_each():
	Events.sector_objectives_completed.disconnect(_on_completed)
	sector_info.free()
	world.free()

func _on_completed():
	completed = true

func _objective(type: Objective.Type, with_previous := false, target_count := 1) -> Objective:
	var objective = Objective.new()
	objective.text = Objective.Type.keys()[type]
	objective.type = type
	objective.target_count = target_count
	objective.with_previous = with_previous
	return objective

func _rows() -> Array:
	return sector_info.objectives_list.get_children()

func _wait_for_next_step():
	await get_tree().create_timer(sector_info.STEP_DELAY + 0.1).timeout
	await next_frame()

func test_all_objectives_show_up_at_once_by_default():
	world.objectives = [_objective(Objective.Type.MINE_ASTEROIDS), _objective(Objective.Type.UPGRADE_SHIPS)]
	sector_info.show_sector_objectives(world)
	assert_eq(_rows().map(func(row): return row.visible), [true, true])

func test_each_step_shows_up_once_the_previous_one_is_done():
	world.objectives_in_steps = true
	world.objectives = [
		_objective(Objective.Type.MINE_ASTEROIDS),
		_objective(Objective.Type.UPGRADE_SHIPS),
		_objective(Objective.Type.DESTROY_ENEMIES, true),
	]
	sector_info.show_sector_objectives(world)
	assert_eq(_rows().map(func(row): return row.visible), [true, false, false])

	Events.asteroid_mined.emit()
	await _wait_for_next_step()
	assert_eq(_rows().map(func(row): return row.visible), [true, true, true], "the second step shows up as a whole")
	assert_false(completed)

## What happens before an objective is shown does not count
func test_an_objective_counts_once_it_is_shown():
	world.objectives_in_steps = true
	world.objectives = [_objective(Objective.Type.UPGRADE_SHIPS), _objective(Objective.Type.UPGRADE_SHIPS, false, 2)]
	sector_info.show_sector_objectives(world)
	Events.ship_upgraded.emit(null)
	await _wait_for_next_step()
	assert_true(_rows()[1].visible)
	assert_eq(_rows()[1].progress, 0, "the first upgrade was for the first step")

	Events.ship_upgraded.emit(null)
	Events.ship_upgraded.emit(null)
	assert_true(completed)

func test_a_done_objective_fades_away():
	world.objectives = [_objective(Objective.Type.MINE_ASTEROIDS), _objective(Objective.Type.UPGRADE_SHIPS)]
	sector_info.show_sector_objectives(world)
	Events.asteroid_mined.emit()
	var row = _rows()[0]
	await get_tree().create_timer(row.POP_DURATION + row.COMPLETED_HOLD_DURATION + row.FADE_DURATION + 0.2).timeout
	assert_eq(_rows().map(func(r): return r.visible), [false, true])

func test_a_radio_line_can_name_its_speaker():
	var radio = load("res://hud/RadioMessage/RadioMessage.gd")
	assert_eq(radio.parse_line("[Civilian] Help!"), ["Civilian", "Help!"])
	assert_eq(radio.parse_line("All ships, report in."), ["Commander", "All ships, report in."])
