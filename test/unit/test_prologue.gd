extends TestCase

const PrologueScene = preload("res://cinematics/prologue/Prologue.tscn")

var prologue: Node

func after_each():
	prologue.free()
	# The prologue loads the game in the background: let it finish
	ResourceLoader.load_threaded_get("res://game/Game.tscn")

## A scene change happens after the frame's animations: the frame is drawn as _ready leaves it
func test_does_not_flash_before_its_animation():
	await get_tree().create_timer(0.05).timeout
	prologue = PrologueScene.instantiate()
	add_child(prologue)
	assert_eq(prologue.animation_player.current_animation, &"prologue")
	assert_almost_eq(prologue.get_node("CanvasLayer/UI/Caption/VBox/Place").visible_ratio, 0.0)
	assert_almost_eq(prologue.get_node("CanvasLayer/UI/Caption/VBox/Subtitle").modulate.a, 0.0)
