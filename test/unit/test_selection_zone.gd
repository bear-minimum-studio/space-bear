extends TestCase

## The pilot's selection only changes when another ship gets closer

var player: Player
var ships: Array = []
var _selections = 0

func before_each():
	player = load("res://ships/player/Player.tscn").instantiate()
	add_child(player)
	# It would turn toward the mouse, and its selection zone with it
	player.rotation_speed = 0.0
	ships = []
	for i in 2:
		var ship = load("res://ships/civilians/TurretShip.tscn").instantiate()
		add_child(ship)
		ships.append(ship)
	_selections = 0
	Events.selected_ship_changed.connect(_count)

func after_each():
	Events.selected_ship_changed.disconnect(_count)
	for ship in ships:
		ship.free()
	player.free()

func _count(_ship):
	_selections += 1

func _place(distances: Array):
	var reference = player.selection_zone.selection_reference.global_position
	for i in ships.size():
		ships[i].global_position = reference + Vector2(0, distances[i])
		ships[i].behavior.target_position = ships[i].global_position
	for i in 4:
		await get_tree().physics_frame

func test_a_ship_is_selected_once_while_it_stays_the_nearest():
	await _place([5.0, 5000.0])
	assert_true(ships[0].selected)
	var contour = ships[0].get_node("Ship").material
	for i in 5:
		await get_tree().physics_frame
	assert_eq(ships[0].get_node("Ship").material, contour, "its contour is not made again")
	assert_eq(_selections, 1)

func test_the_selection_goes_to_the_nearest_ship():
	await _place([5.0, 30.0])
	assert_true(ships[0].selected)
	await _place([30.0, 5.0])
	assert_false(ships[0].selected)
	assert_true(ships[1].selected)

func test_a_ship_left_behind_is_no_longer_selected():
	await _place([5.0, 5000.0])
	await _place([5000.0, 5000.0])
	assert_false(ships[0].selected)
	assert_null(player.selection_zone.current_selection)
