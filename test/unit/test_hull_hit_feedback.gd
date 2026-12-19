extends TestCase

const FeedbackScene = preload("res://components/health/HullHitFeedback.tscn")

var ship: Node2D
var health: HealthSystem
var feedback: Node2D
var camera: Camera2D

func before_each():
	camera = Camera2D.new()
	camera.set_script(load("res://game/Camera.gd"))
	add_child(camera)
	camera.make_current()
	ship = Node2D.new()
	health = HealthSystem.new()
	health.max_health = 100
	health.should_free_on_death = false
	ship.add_child(health)
	feedback = FeedbackScene.instantiate()
	feedback.health_system = health
	ship.add_child(feedback)
	add_child(ship)

func after_each():
	ship.free()
	camera.free()

func test_a_hull_hit_shakes_the_screen_and_thuds():
	health.on_hit(1)
	assert_true(camera._shake > 0.0, "the screen shakes")
	assert_true(feedback.sound.playing, "the hit is heard")

func test_a_burst_of_hits_shakes_only_once():
	for i in 10:
		health.on_hit(1)
	assert_almost_eq(camera._shake, feedback.shake, 0.001)

func test_hits_shake_again_after_the_cooldown():
	health.on_hit(1)
	await get_tree().create_timer(feedback.cooldown.wait_time + 0.05).timeout
	camera._shake = 0.0
	health.on_hit(1)
	assert_true(camera._shake > 0.0)

func test_a_heal_does_not_shake():
	health.on_hit(1)
	camera._shake = 0.0
	feedback.cooldown.stop()
	health.heal(1)
	assert_eq(camera._shake, 0.0)

func test_a_far_away_ship_does_not_shake_the_screen():
	ship.position = Vector2(feedback.shake_distance * 2, 0)
	health.on_hit(1)
	assert_eq(camera._shake, 0.0)

func test_the_pilot_and_the_mothership_have_it():
	for path in ["res://player/Player.tscn", "res://npc/mother-ship/MotherShip.tscn"]:
		var scene = load(path).instantiate()
		var hull_feedback = scene.get_node_or_null("HullHitFeedback")
		assert_not_null(hull_feedback, path)
		if hull_feedback != null:
			assert_eq(hull_feedback.health_system, scene.get_node("HealthSystem"), path)
		scene.free()
