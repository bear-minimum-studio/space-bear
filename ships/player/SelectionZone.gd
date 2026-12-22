extends Area2D

@onready var selection_reference = $SelectionReference

var current_selection: Node2D = null:
	set(value):
		if current_selection == value:
			# Don't spam with new events if still seeing the same ship
			return
		current_selection = value
		Events.selected_ship_changed.emit(value)

## Nothing gets selected while the pilot is not in control, as during its arrival in a sector
@onready var player: Player = get_parent()

func _physics_process(_delta):
	if not player.controls_enabled:
		_clear_selection()
		return

	var bodies = get_overlapping_bodies()
	# Only ships that can still be upgraded: selecting is only for upgrading
	var selectable_bodies = bodies.filter(func(body): return body.has_method("select") and ShipCatalog.is_upgradable(body))
	var nearest = Helpers.find_nearest_node(selection_reference, selectable_bodies)
	if nearest == null:
		# The selected ship may have just become fully upgraded
		_clear_selection()
		return
	
	for body in bodies.filter(func(body): return body.has_method("unselect")):
		body.unselect()

	nearest.select()
	current_selection = nearest

func _on_body_exited(body):
	if body.has_method("unselect"):
		body.unselect()
		if body == current_selection:
			current_selection = null

func _clear_selection():
	if is_instance_valid(current_selection) and current_selection.has_method("unselect"):
		current_selection.unselect()
	current_selection = null
