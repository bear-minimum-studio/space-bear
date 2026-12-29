class_name UpgradeMenu
extends Control

## The list of what a ship can become, on the right of the screen. One line is always selected: the arrows,
## the stick or the mouse over a line change it, OK or a click picks it, back or the upgrade button closes the menu.
## The numbers of the selected one are under the ship, on the left.
## With a finger, the first touch selects a line and the second one picks it, to see its preview in between.
## It only says what the player does: see ShipUpgradeHandler for the pause, the preview and the purchase.

signal upgrade_selected(upgrade: ShipCatalogResourceElement)
signal upgrade_picked(upgrade: ShipCatalogResourceElement)
signal cancelled

const CLOSING_ACTIONS: Array[StringName] = [&"ui_cancel", &"pause", &"upgrade"]

@export var option_scene: PackedScene

@onready var options: Container = $Content/Options
## The ore of the fleet
@onready var ore_count = $Content/Top/Ore
@onready var details: UpgradeDetails = $Details
@onready var animation_player: AnimationPlayer = $AnimationPlayer

var selected: UpgradeOption = null

func open(upgrades: Array[ShipCatalogResourceElement], ore: int):
	_remove_options()
	ore_count.amount = ore
	# Of the previous opening: nothing is toggled in it
	var group = ButtonGroup.new()
	for upgrade in upgrades:
		var option: UpgradeOption = option_scene.instantiate()
		option.button_group = group
		options.add_child(option)
		option.setup(upgrade, upgrade.price <= ore)
		option.pressed.connect(_on_option_pressed.bind(option))
		option.mouse_entered.connect(_on_option_hovered.bind(option))
	show()
	Helpers.restart_animation(animation_player, &"open")
	var first = Helpers.find_in_array(options.get_children(), func(option): return option.affordable)
	_select(first if first != null else options.get_child(0))

func close():
	hide()
	selected = null

func _remove_options():
	for option in options.get_children():
		options.remove_child(option)
		option.queue_free()

func _input(event):
	if not visible:
		return
	if event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		_pick(selected)
	elif CLOSING_ACTIONS.any(func(action): return event.is_action_pressed(action)):
		# The pause menu must not open with the same press
		get_viewport().set_input_as_handled()
		cancelled.emit()

## Not in _input: a stick sends many events while it is pushed
func _process(_delta):
	if not visible:
		return
	if Input.is_action_just_pressed(&"ui_up") or Input.is_action_just_pressed(&"go_up"):
		_move_selection(-1)
	elif Input.is_action_just_pressed(&"ui_down") or Input.is_action_just_pressed(&"go_down"):
		_move_selection(1)

func _move_selection(step: int):
	_select(options.get_child(posmod(selected.get_index() + step, options.get_child_count())))

func _select(option: UpgradeOption):
	option.button_pressed = true
	if option == selected:
		return
	selected = option
	details.show_upgrade(option.upgrade)
	upgrade_selected.emit(option.upgrade)

func _pick(option: UpgradeOption):
	if option.affordable:
		upgrade_picked.emit(option.upgrade)
	else:
		option.refuse()

func _on_option_hovered(option: UpgradeOption):
	if InputMode.is_mouse():
		_select(option)

func _on_option_pressed(option: UpgradeOption):
	if InputMode.is_touch() and option != selected:
		_select(option)
		return
	_select(option)
	_pick(option)

func _on_back_pressed():
	cancelled.emit()
