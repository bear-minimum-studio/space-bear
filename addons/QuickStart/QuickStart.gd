@tool
extends EditorPlugin

## A menu next to Play that runs, in one click:
## - a sector preset: a scene of test/sectors/, the game started straight into a sector
##   with a ready-made fleet and ore
## - a test scene: a scene of test/
## The lists are read again each time the menu opens, so new scenes show up on their own.

const SECTORS_DIR = "res://test/sectors/"
const TEST_SCENES_DIR = "res://test/"
## Scenes of test/ that are not meant to be run on their own
const HIDDEN_TEST_SCENES = ["TestWorld.tscn"]

var _button: MenuButton
## Scene path of each menu item, by item id
var _paths: Array[String] = []

func _enter_tree():
	_button = MenuButton.new()
	_button.text = "Quick start"
	_button.tooltip_text = "Start a sector preset or a test scene"
	_button.flat = false
	add_control_to_container(CONTAINER_TOOLBAR, _button)
	_button.icon = EditorInterface.get_editor_theme().get_icon(&"PlayStart", &"EditorIcons")
	_button.about_to_popup.connect(_fill_menu)
	_button.get_popup().id_pressed.connect(_on_id_pressed)

func _exit_tree():
	remove_control_from_container(CONTAINER_TOOLBAR, _button)
	_button.queue_free()

func _fill_menu():
	var popup = _button.get_popup()
	popup.clear()
	_paths.clear()
	_add_section(popup, "Sectors", _scenes_in(SECTORS_DIR))
	var tests = _scenes_in(TEST_SCENES_DIR).filter(
		func(path): return not path.get_file() in HIDDEN_TEST_SCENES)
	_add_section(popup, "Test scenes", tests)

func _add_section(popup: PopupMenu, title: String, paths: Array):
	popup.add_separator(title)
	if paths.is_empty():
		popup.add_item("(none)")
		popup.set_item_disabled(popup.item_count - 1, true)
		return
	for path in paths:
		popup.add_item(path.get_file().get_basename().capitalize(), _paths.size())
		popup.set_item_tooltip(popup.item_count - 1, path)
		_paths.append(path)

func _scenes_in(dir: String) -> Array:
	var scenes = Array(DirAccess.get_files_at(dir)).filter(
		func(file): return file.get_extension() == "tscn")
	scenes.sort()
	return scenes.map(func(file): return dir + file)

func _on_id_pressed(id: int):
	if id >= 0 and id < _paths.size():
		EditorInterface.play_custom_scene(_paths[id])
