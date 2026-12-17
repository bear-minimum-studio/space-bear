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
