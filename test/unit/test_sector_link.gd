extends TestCase

func test_a_link_opens_each_sector():
	var game = load("res://game/Game.tscn").instantiate()
	var sectors = game.worlds.size()
	game.free()
	for sector in range(1, sectors + 1):
		var path = SectorLink.scene_for("?sector=%d" % sector)
		assert_ne(path, "", "sector %d" % sector)
		var scene = load(path).instantiate()
		assert_eq(scene.first_world, sector - 1, "?sector=%d opens the right one" % sector)
		scene.free()

func test_other_parameters_are_ignored():
	assert_eq(SectorLink.scene_for("?a=1&sector=4&b"), "res://test/sectors/Sector4.tscn")

func test_a_link_without_a_valid_sector_opens_the_menu():
	for query in ["", "?", "?sector", "?sector=", "?sector=0", "?sector=99", "?sector=-2", "?sector=../x", "?other=4", "null"]:
		assert_eq(SectorLink.scene_for(query), "", query)
