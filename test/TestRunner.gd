extends Node

## Runs every test case of test/unit/ and quits with 0 if they all pass, 1 otherwise.
##   godot --headless --fixed-fps 60 --path . res://test/TestRunner.tscn
## --fixed-fps 60 runs the game as fast as possible instead of in real time.
## Only the files whose path contains a word given after "--" are run:
##   godot --headless --fixed-fps 60 --path . res://test/TestRunner.tscn -- health catalog

const TESTS_DIR = "res://test/unit/"
## A script error does not stop Godot: quit instead of hanging forever.
## In real seconds, as the time of the game runs faster with --fixed-fps
const MAX_DURATION = 300.0

## Collects the script errors, so that a test that crashes fails instead of passing
class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	var _mutex = Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT and error_type != ERROR_TYPE_ERROR:
			return
		_mutex.lock()
		errors.append("%s (%s:%d in %s)" % [rationale if rationale != "" else code, file, line, function])
		_mutex.unlock()

	func take() -> Array[String]:
		_mutex.lock()
		var taken = errors.duplicate()
		errors.clear()
		_mutex.unlock()
		return taken

var _errors = ErrorCatcher.new()

func _ready():
	# Nobody to read them (see test_dialogue.gd, which turns them back on)
	Dialogue.enabled = false
	OS.add_logger(_errors)
	get_tree().process_frame.connect(_check_duration)

	var filters = OS.get_cmdline_user_args()
	var passed = 0
	var failed: Array[String] = []

	for path in _find_test_files(TESTS_DIR):
		if not _matches(path, filters):
			continue
		print(path.trim_prefix(TESTS_DIR))
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			failed.append(path.get_file())
			print("  FAIL  the script does not compile")
			continue
		for method in script.get_script_method_list():
			var test_name: String = method.name
			if not test_name.begins_with("test_"):
				continue
			_errors.take()
			var test_case: TestCase = script.new()
			add_child(test_case)
			await test_case.before_each()
			await test_case.call(test_name)
			await test_case.after_each()
			var failures = test_case._failures + _errors.take()
			if failures.is_empty():
				passed += 1
				print("  ok    ", test_name)
			else:
				failed.append("%s > %s" % [path.get_file(), test_name])
				print("  FAIL  ", test_name)
				for failure in failures:
					print("        ", failure)
			test_case.queue_free()
			await get_tree().process_frame

	print("\n%d passed, %d failed" % [passed, failed.size()])
	for name in failed:
		print("  FAIL ", name)
	OS.remove_logger(_errors)
	get_tree().quit(0 if failed.is_empty() and passed > 0 else 1)

func _matches(path: String, filters: PackedStringArray) -> bool:
	if filters.is_empty():
		return true
	for filter in filters:
		if filter in path:
			return true
	return false

func _check_duration():
	if Time.get_ticks_msec() < MAX_DURATION * 1000.0:
		return
	printerr("Tests still running after %d s: stopped" % MAX_DURATION)
	get_tree().quit(1)

func _find_test_files(dir_path: String) -> Array[String]:
	var files: Array[String] = []
	for dir in DirAccess.get_directories_at(dir_path):
		files.append_array(_find_test_files(dir_path.path_join(dir)))
	for file in DirAccess.get_files_at(dir_path):
		if file.begins_with("test_") and file.ends_with(".gd"):
			files.append(dir_path.path_join(file))
	files.sort()
	return files
