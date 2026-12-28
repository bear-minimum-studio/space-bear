extends VBoxContainer

@export_group("Pace")
## How long the objectives stay on screen at the start of a sector
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var mission_display_duration = 8.0
const MISSION_FADE_DURATION = 1.0
## Once every tracked objective is done, how long they stay before fading out
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var completed_display_duration = 3.0
## Pause between a step being done and the next one being announced
@export_range(0.0, 10.0, 0.05, "or_greater", "suffix:s") var step_delay = 1.5

const OBJECTIVE_ROW_SCENE = preload("res://ui/hud/sector-info/ObjectiveRow.tscn")

@onready var mission_panel = $Mission
@onready var objectives_list = $Mission/Objectives

var _mission_tween: Tween
var _rows = []
## Rows of each step, in order
var _steps: Array[Array] = []
var _current_step = -1
## The next step is being announced
var _revealing = false
var _keep_visible = false
## Upgrades of the sector that no shown objective took yet: the next upgrade objective gets them
var _spare_upgrades = 0
## Whether an upgrade can still be made. An upgrade objective that cannot be done anymore
## (every ship upgraded, or no ore and none left to get) is done: the player must never get stuck on it.
## Short of ore with asteroids left to mine, it waits: the upgrade is the objective.
var upgrade_still_possible: Callable = ShipCatalog.upgrade_still_possible
## Bumped each time a sector's objectives are shown, so that a reveal from
## a previous sector that is still waiting does nothing
var _generation = 0

func _ready():
	Events.ship_upgraded.connect(_on_ship_upgraded)
	FlockResources.resources_change.connect(_check_upgrade_objectives.call_deferred)
	# The last asteroid or enemy gone: no more ore to get
	Events.asteroid_mined.connect(_check_upgrade_objectives.call_deferred)
	Events.dead_ship.connect(func(_ship): _check_upgrade_objectives.call_deferred())

## Show the world's objectives at the start of the sector, then fade them out
## so they don't cover the play area, unless the world keeps them visible.
## In a world with objectives in steps, each step shows up once the previous one is done,
## along with its objectives' messages.
## An objective only counts what happens once it is shown.
func show_sector_objectives(world: AbstractWorld):
	_generation += 1
	var generation = _generation
	_cancel_fade()
	for row in _rows:
		row.queue_free()
	_rows.clear()
	_steps.clear()
	_current_step = -1
	_revealing = false
	_spare_upgrades = 0
	_keep_visible = world.keep_mission_visible

	var objectives = world.objectives if world.objectives.size() > 0 else _objectives_from_text(world.mission)
	for objective in objectives:
		var row = OBJECTIVE_ROW_SCENE.instantiate()
		row.setup(objective)
		row.completed.connect(_on_objective_completed)
		row.faded.connect(_on_objective_faded)
		row.visible = false
		objectives_list.add_child(row)
		_rows.append(row)
		var new_step = _steps.is_empty() or (world.objectives_in_steps and not objective.with_previous)
		if new_step:
			_steps.append([])
		_steps[-1].append(row)

	mission_panel.visible = false
	if _rows.is_empty():
		return
	_reveal_next_step(generation, world)

## Shows the objectives of the next step, while the commander announces them.
## The first step waits for the end of the sector's intro, so that only one thing is said at a time,
## but it counts from the start of the sector.
func _reveal_next_step(generation: int, world: AbstractWorld = null):
	_revealing = true
	_current_step += 1
	var step: Array = _steps[_current_step]
	if _current_step > 0:
		await get_tree().create_timer(step_delay, false).timeout
		if generation != _generation:
			return
	for row in step:
		row.is_tracking = true
	if world != null and world.intro_pending:
		await world.intro_done
		if generation != _generation:
			return
	for row in step:
		# Done during the intro: it already went by
		row.visible = not row.is_completed
		while _spare_upgrades > 0 and row.objective.type == Objective.Type.UPGRADE_SHIPS and not row.is_completed:
			_spare_upgrades -= 1
			row.advance()
		if row.objective.message != "":
			Events.dialogue.emit(row.objective.message)
	Events.objective_step_shown.emit(_current_step)

	_cancel_fade()
	# Nothing left to show if the whole step was done during the intro
	var has_rows_to_show = step.any(func(row): return row.visible)
	if has_rows_to_show and (not mission_panel.visible or mission_panel.modulate.a < 1.0):
		# Still fading out: it comes back from there, dropping to 0 would make it flicker
		if not mission_panel.visible:
			mission_panel.modulate.a = 0.0
			mission_panel.visible = true
		_mission_tween = create_tween()
		_mission_tween.tween_property(mission_panel, "modulate:a", 1.0, MISSION_FADE_DURATION)
	if has_rows_to_show and not _keep_visible:
		_fade_out_after(mission_display_duration)
	_revealing = false
	_check_upgrade_objectives()
	# A step with nothing to track is done right away
	_on_objective_completed()

## The upgrade goes to the first upgrade objective shown, or is kept for the next one
func _on_ship_upgraded(_ship):
	var rows = _upgrade_rows()
	if rows.is_empty():
		_spare_upgrades += 1
	else:
		rows[0].advance()
	_check_upgrade_objectives.call_deferred()

## Shown upgrade objectives still to do
func _upgrade_rows() -> Array:
	return _rows.filter(func(row): return row.is_tracking and not row.is_completed \
		and row.objective.type == Objective.Type.UPGRADE_SHIPS)

func _check_upgrade_objectives():
	var rows = _upgrade_rows()
	if not rows.is_empty() and not upgrade_still_possible.call():
		for row in rows:
			row.complete()

## Nothing left to show: the panel goes away until the next step
func _on_objective_faded():
	if _revealing or not mission_panel.visible:
		return
	if _rows.all(func(row): return not row.visible):
		_fade_out_after(0.0)

func _is_step_done(step: Array) -> bool:
	return step.all(func(row): return row.objective.type == Objective.Type.NONE or row.is_completed)

func _on_objective_completed():
	if _revealing or _current_step < 0 or not _is_step_done(_steps[_current_step]):
		return
	if _current_step + 1 < _steps.size():
		_reveal_next_step(_generation)
		return
	var tracked_rows = _rows.filter(func(row): return row.objective.type != Objective.Type.NONE)
	if tracked_rows.is_empty():
		return
	_fade_out_after(completed_display_duration)
	Events.sector_objectives_completed.emit()

func _cancel_fade():
	if _mission_tween:
		_mission_tween.kill()
		_mission_tween = null

func _fade_out_after(delay: float):
	_cancel_fade()
	_mission_tween = create_tween()
	_mission_tween.tween_interval(delay)
	_mission_tween.tween_property(mission_panel, "modulate:a", 0.0, MISSION_FADE_DURATION)
	_mission_tween.tween_callback(mission_panel.hide)

## Worlds without tracked objectives describe them as text, one per line
func _objectives_from_text(mission: String) -> Array[Objective]:
	var objectives: Array[Objective] = []
	for line in mission.split("\n", false):
		var text = line.strip_edges().trim_prefix("-").strip_edges()
		if text != "":
			var objective = Objective.new()
			objective.text = text
			objectives.append(objective)
	return objectives
