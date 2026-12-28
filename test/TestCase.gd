class_name TestCase
extends Node

## Base class for automated tests, run by TestRunner.
## Every method whose name starts with "test_" is a test. It can await.
## The test case is in the scene tree while its tests run.

var _failures: Array[String] = []

## Called before every test
func before_each():
	pass

## Called after every test, even a failed one
func after_each():
	pass

func fail(message: String):
	var line = ""
	for frame in get_stack():
		if frame.source != get_script().resource_path:
			continue
		line = " (line %d)" % frame.line
		break
	_failures.append(message + line)

func assert_true(condition: bool, message := "expected true"):
	if not condition:
		fail(message)

func assert_false(condition: bool, message := "expected false"):
	if condition:
		fail(message)

func assert_eq(actual, expected, message := ""):
	if typeof(actual) != typeof(expected) or actual != expected:
		fail("%sexpected %s, got %s" % [_prefix(message), _show(expected), _show(actual)])

func assert_ne(actual, not_expected, message := ""):
	if typeof(actual) == typeof(not_expected) and actual == not_expected:
		fail("%sdid not expect %s" % [_prefix(message), _show(not_expected)])

func assert_almost_eq(actual: float, expected: float, tolerance := 0.0001, message := ""):
	if absf(actual - expected) > tolerance:
		fail("%sexpected %s ± %s, got %s" % [_prefix(message), expected, tolerance, actual])

func assert_null(value, message := ""):
	if value != null:
		fail("%sexpected null, got %s" % [_prefix(message), _show(value)])

func assert_not_null(value, message := ""):
	if value == null:
		fail("%sexpected a value, got null" % _prefix(message))

## Waits for the frame to end, so that queue_free() and deferred calls have happened
func next_frame():
	await get_tree().process_frame

## The scene of a civilian ship, from its name ("ShieldShip2"): both levels of a ship are in the same folder
func civilian_scene(ship_name: String) -> PackedScene:
	return load("res://ships/civilians/%s/%s.tscn" % [ship_name.trim_suffix("2").to_kebab_case(), ship_name])

func _prefix(message: String) -> String:
	return "" if message == "" else message + ": "

func _show(value) -> String:
	if value is Object:
		return str(value)
	return var_to_str(value)
