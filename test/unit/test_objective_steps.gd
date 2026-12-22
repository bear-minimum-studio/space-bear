extends TestCase

## Objectives showing up one step at a time

var sector_info: Node
var world: AbstractWorld
var completed = false

func before_each():
	sector_info = load("res://ui/hud/sector-info/SectorInfo.tscn").instantiate()
	add_child(sector_info)
	# No fleet here: as if it could always afford an upgrade, unless a test says otherwise
	sector_info.upgrade_still_possible = func(): return true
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

## An upgrade made before an upgrade objective shows up counts for it, once
func test_an_upgrade_made_early_counts_once():
	world.objectives_in_steps = true
	world.objectives = [
		_objective(Objective.Type.UPGRADE_SHIPS),
		_objective(Objective.Type.MINE_ASTEROIDS),
		_objective(Objective.Type.UPGRADE_SHIPS, false, 2),
	]
	sector_info.show_sector_objectives(world)
	Events.ship_upgraded.emit(null)
	await _wait_for_next_step()
	# One for the first objective, one kept for the last one
	Events.ship_upgraded.emit(null)
	Events.asteroid_mined.emit()
	await _wait_for_next_step()
	assert_eq(_rows()[2].progress, 1)
	assert_false(completed)

	Events.ship_upgraded.emit(null)
	assert_true(completed)

## No ore left or nothing left to upgrade: the objective must not block the sector
func test_an_upgrade_objective_that_cannot_be_done_is_done():
	sector_info.upgrade_still_possible = func(): return false
	world.objectives = [_objective(Objective.Type.UPGRADE_SHIPS, false, 3)]
	sector_info.show_sector_objectives(world)
	await next_frame()
	assert_true(completed)

func test_a_done_objective_fades_away():
	world.objectives = [_objective(Objective.Type.MINE_ASTEROIDS), _objective(Objective.Type.UPGRADE_SHIPS)]
	sector_info.show_sector_objectives(world)
	Events.asteroid_mined.emit()
	var row = _rows()[0]
	await get_tree().create_timer(row.POP_DURATION + row.COMPLETED_HOLD_DURATION + row.FADE_DURATION + 0.2).timeout
	assert_eq(_rows().map(func(r): return r.visible), [false, true])

## The commander's intro comes first, then the first objectives show up.
## They count from the start of the sector anyway.
func test_the_first_step_waits_for_the_intro_but_counts_from_the_start():
	world.objectives = [_objective(Objective.Type.MINE_ASTEROIDS, false, 2)]
	world.intro_pending = true
	sector_info.show_sector_objectives(world)
	assert_false(_rows()[0].visible, "the intro is still being said")
	Events.asteroid_mined.emit()
	world.intro_pending = false
	world.intro_done.emit()
	await next_frame()
	assert_true(_rows()[0].visible)
	assert_eq(_rows()[0].progress, 1)

func test_a_radio_line_can_name_its_speaker():
	var radio = load("res://ui/hud/radio-message/RadioMessage.gd")
	assert_eq(radio.parse_line("[Civilian] Help!"), ["Civilian", "Help!"])
	assert_eq(radio.parse_line("All ships, report in."), ["Commander", "All ships, report in."])

## Short of ore with ore left to get, the upgrade objective waits for the player
func test_an_upgrade_objective_waits_while_an_upgrade_is_possible():
	world.objectives = [_objective(Objective.Type.UPGRADE_SHIPS)]
	sector_info.show_sector_objectives(world)
	FlockResources.earn_resources(1)
	await next_frame()
	await next_frame()
	assert_false(completed)
