extends TestCase

const ShipScene = preload("res://cinematics/prologue/CinematicShip.tscn")
const ShipTexture = preload("res://weapons/turrets/tourelle.png")

var parent: Node2D
var ship: CinematicShip
var struck_ships: Array = []

func before_each():
	struck_ships = []
	parent = Node2D.new()
	add_child(parent)
	ship = ShipScene.instantiate()
	ship.texture = ShipTexture
	ship.position = Vector2(300, 0)
	parent.add_child(ship)

func after_each():
	parent.free()

func _shoot(angle: float) -> CinematicBullet:
	var targets: Array[CinematicShip] = [ship]
	var bullet = CinematicFx.shoot(parent, Vector2.ZERO, angle, Color.WHITE, 3000.0, 600.0, targets)
	bullet.struck.connect(func(hit_ship): struck_ships.append(hit_ship))
	return bullet

func _explosions() -> int:
	return parent.get_children().filter(func(node): return node.scene_file_path == CinematicFx.EXPLOSION_SCENE.resource_path).size()

func test_a_shot_blows_up_on_the_ship_it_touches():
	var bullet = _shoot(0.0)
	await bullet.tree_exited
	assert_eq(struck_ships, [ship])
	assert_eq(_explosions(), 1)

func test_a_shot_that_touches_nothing_goes_away():
	var bullet = _shoot(PI / 2)
	await bullet.tree_exited
	assert_eq(struck_ships, [])
	assert_eq(_explosions(), 0)

func test_a_shot_goes_through_a_destroyed_ship():
	ship.visible = false
	var bullet = _shoot(0.0)
	await bullet.tree_exited
	assert_eq(struck_ships, [])
