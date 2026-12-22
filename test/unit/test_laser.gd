extends TestCase

func test_lasers_do_not_share_the_length_of_their_particles():
	var lasers = []
	for i in 2:
		var laser = load("res://weapons/projectiles/laser/Laser.tscn").instantiate()
		add_child(laser)
		lasers.append(laser)
	lasers[0].laser_range = 100.0
	lasers[1].laser_range = 300.0
	assert_almost_eq(lasers[0].long_particles.process_material.emission_box_extents.x, 50.0)
	for laser in lasers:
		laser.free()
