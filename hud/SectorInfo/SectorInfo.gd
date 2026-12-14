extends VBoxContainer

## How long the objectives stay on screen at the start of a sector
const MISSION_DISPLAY_DURATION = 8.0
const MISSION_FADE_DURATION = 1.0
## Once every tracked objective is done, how long they stay before fading out
const COMPLETED_DISPLAY_DURATION = 3.0

const OBJECTIVE_ROW_SCENE = preload("res://world/objectives/ObjectiveRow.tscn")

@onready var sector_number_label = $SectorNumber
@onready var mission_panel = $Mission
@onready var objectives_list = $Mission/Objectives

var _mission_tween: Tween
var _rows = []
## Bumped each time a sector's objectives are shown, so that a reveal from
## a previous sector that is still waiting does nothing
var _generation = 0

func set_sector_number(sector_number: int):
	sector_number_label.text = "Sector %s" % sector_number

## Show the world's objectives at the start of the sector, then fade them out
## so they don't cover the play area, unless the world keeps them visible.
## When the commander has something to say first, they show up once the commander is done talking.
## They are tracked from the start anyway, so that nothing done meanwhile is lost.
func show_sector_objectives(world: AbstractWorld):
	_generation += 1
	var generation = _generation
	_cancel_fade()
	for row in _rows:
		row.queue_free()
	_rows.clear()

	var objectives = world.objectives if world.objectives.size() > 0 else _objectives_from_text(world.mission)
	for objective in objectives:
		var row = OBJECTIVE_ROW_SCENE.instantiate()
		row.setup(objective)
		row.completed.connect(_on_objective_completed)
		objectives_list.add_child(row)
		_rows.append(row)

	mission_panel.visible = false
	if _rows.is_empty():
		return
	if world.intro_message != "":
		await Events.radio_messages_done
		if generation != _generation:
			return

	mission_panel.visible = true
	mission_panel.modulate.a = 0.0
	create_tween().tween_property(mission_panel, "modulate:a", 1.0, MISSION_FADE_DURATION)
	if world.keep_mission_visible:
		_cancel_fade()
	else:
		_fade_out_after(MISSION_DISPLAY_DURATION)

func _on_objective_completed():
	var tracked_rows = _rows.filter(func(row): return row.objective.type != Objective.Type.NONE)
	if tracked_rows.all(func(row): return row.is_completed):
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
