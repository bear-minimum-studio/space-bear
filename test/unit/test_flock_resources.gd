extends TestCase

var _changes = 0

func before_each():
	FlockResources.reset()
	_changes = 0
	FlockResources.resources_change.connect(_on_change)

func after_each():
	FlockResources.resources_change.disconnect(_on_change)
	FlockResources.reset()

func _on_change():
	_changes += 1

func test_starts_with_initial_resources():
	assert_eq(FlockResources.get_resources(), FlockResources.initial_resources)

func test_earning_and_spending():
	FlockResources.earn_resources(7)
	FlockResources.spend_resource(3)
	assert_eq(FlockResources.get_resources(), FlockResources.initial_resources + 4)
	assert_eq(_changes, 2, "one signal per change")

func test_reset_goes_back_to_initial_resources():
	FlockResources.earn_resources(50)
	FlockResources.reset()
	assert_eq(FlockResources.get_resources(), FlockResources.initial_resources)

## Several gains in a row show up as one amount above the counter
func test_the_hud_adds_up_the_gains():
	var hud = load("res://ui/hud/resources/ResourcesHUD.tscn").instantiate()
	add_child(hud)
	assert_false(hud.gain_label.visible)
	FlockResources.earn_resources(5)
	FlockResources.earn_resources(7)
	hud.animation_player.advance(0.0)
	assert_true(hud.gain_label.visible)
	assert_eq(hud.gain_label.text, "+12")
	hud.animation_player.advance(3.0)
	assert_false(hud.gain_label.visible)
	FlockResources.earn_resources(3)
	assert_eq(hud.gain_label.text, "+3", "a new gain, later, starts over")
	hud.free()
