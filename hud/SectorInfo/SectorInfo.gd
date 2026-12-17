extends VBoxContainer

## How long the objectives stay on screen at the start of a sector
const MISSION_DISPLAY_DURATION = 8.0
const MISSION_FADE_DURATION = 1.0
## Once every tracked objective is done, how long they stay before fading out
const COMPLETED_DISPLAY_DURATION = 3.0
## Pause between a step being done and the next one being announced
const STEP_DELAY = 1.5

const OBJECTIVE_ROW_SCENE = preload("res://world/objectives/ObjectiveRow.tscn")

@onready var sector_number_label = $SectorNumber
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
## Bumped each time a sector's objectives are shown, so that a reveal from
## a previous sector that is still waiting does nothing
var _generation = 0

func set_sector_number(sector_number: int):
	sector_number_label.text = "Sector %s" % sector_number

## Show the world's objectives at the start of the sector, then fade them out
## so they don't cover the play area, unless the world keeps them visible.
## When the commander has something to say first, they show up once the commander is done talking.
## In a world with objectives in steps, each step shows up once the previous one is done,
## after its objectives' messages.
## They are all tracked from the start anyway, so that nothing done meanwhile is lost.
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
	_keep_visible = world.keep_mission_visible

	var objectives = world.objectives if world.objectives.size() > 0 else _objectives_from_text(world.mission)
	for objective in objectives:
		var row = OBJECTIVE_ROW_SCENE.instantiate()
		row.setup(objective)
		row.completed.connect(_on_objective_completed)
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
	if world.intro_message != "":
		await _radio_message_done(world.intro_message)
		if generation != _generation:
			return
	_reveal_next_step(generation)

## Shows the objectives of the next step, once the commander has announced them
func _reveal_next_step(generation: int):
	_revealing = true
	_current_step += 1
	var step: Array = _steps[_current_step]
	if _current_step > 0:
		await get_tree().create_timer(STEP_DELAY, false).timeout
		if generation != _generation:
			return
	var messages = step.map(func(row): return row.objective.message).filter(func(message): return message != "")
	for message in messages:
		Events.radio_message.emit(message)
	# Other messages may be said meanwhile: only the step's own ones are waited for
	if not messages.is_empty():
		await _radio_message_done(messages[-1])
		if generation != _generation:
			return

	for row in step:
		row.visible = true
	_cancel_fade()
	if not mission_panel.visible or mission_panel.modulate.a < 1.0:
		mission_panel.visible = true
		mission_panel.modulate.a = 0.0
		_mission_tween = create_tween()
		_mission_tween.tween_property(mission_panel, "modulate:a", 1.0, MISSION_FADE_DURATION)
	if not _keep_visible:
		_fade_out_after(MISSION_DISPLAY_DURATION)
	_revealing = false
	# Done before it even showed up
	_on_objective_completed()

func _radio_message_done(message: String):
	while true:
		var done = await Events.radio_message_done
		if done == message:
			return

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
	_fade_out_after(COMPLETED_DISPLAY_DURATION)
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
