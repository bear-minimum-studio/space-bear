extends HBoxContainer

## Displays one objective and tracks its progress through Events, once it is shown

signal completed
## Done, it faded away and no longer takes room in the list
signal faded

const COMPLETED_COLOR = Color(1.0, 0.85, 0.3)
const POP_SCALE = 1.3
const POP_DURATION = 0.3
## Once completed, how long it stays checked before fading away
const COMPLETED_HOLD_DURATION = 1.5
const FADE_DURATION = 0.6

@onready var checkbox: Panel = $Checkbox
@onready var bullet: Label = $Bullet
@onready var label: Label = $Label

var objective: Objective
var progress = 0
var is_completed = false
## Only what happens once the objective is shown counts
var is_tracking = false

func setup(new_objective: Objective):
	objective = new_objective

func _ready():
	var is_tracked = objective.type != Objective.Type.NONE
	checkbox.visible = is_tracked
	bullet.visible = not is_tracked
	_update_text()

	match objective.type:
		# Upgrades are handed out by the objectives panel, so that each one counts once
		Objective.Type.DESTROY_ENEMIES:
			Events.dead_ship.connect(_on_dead_ship)
		Objective.Type.MINE_ASTEROIDS:
			Events.asteroid_mined.connect(_advance)
		Objective.Type.RESCUE_SHIPS:
			Events.ship_rescued.connect(_advance.unbind(1))
		Objective.Type.COLLECT_FUEL:
			Events.fuel_collected.connect(_advance)

func _on_dead_ship(ship):
	if ship.is_in_group(Groups.ENEMY):
		_advance()

func advance():
	_advance()

## Done without the player doing it all, when there is nothing left to do
func complete():
	if not is_completed:
		_complete()

func _advance():
	if is_completed or not is_tracking:
		return
	progress += 1
	_update_text()
	if progress >= objective.target_count:
		_complete()

func _update_text():
	label.text = objective.text
	if objective.target_count > 1:
		label.text += " (%d/%d)" % [progress, objective.target_count]

func _complete():
	is_completed = true
	checkbox.add_theme_stylebox_override("panel", checkbox.get_theme_stylebox("panel").duplicate())
	checkbox.get_theme_stylebox("panel").bg_color = COMPLETED_COLOR
	label.modulate = COMPLETED_COLOR

	pivot_offset = Vector2(0, size.y / 2)
	scale = Vector2.ONE * POP_SCALE
	var tween = create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, POP_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(COMPLETED_HOLD_DURATION)
	tween.tween_property(self, "modulate:a", 0.0, FADE_DURATION)
	tween.tween_callback(func():
		visible = false
		faded.emit())
	completed.emit()
