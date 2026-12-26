extends SceneTree
## Base for headless tests. Runs every method whose name starts with "test_",
## then exits 0 if all checks passed or 1 if any failed. With "-- --part=2/3" it runs
## only every third one, from the second, so that a slow file can be run in parts.

## Script errors stop a test early without failing it, so count them too.
class ErrorCounter extends Logger:
	var count := 0

	func _log_error(
		_function: String, _file: String, _line: int, _code: String, _rationale: String,
		_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]
	) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			count += 1


var _errors := ErrorCounter.new()
var _failures := 0
var _checks := 0
var _current := ""


func _initialize() -> void:
	OS.add_logger(_errors)
	var part := Vector2i(1, 1)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--part="):
			var numbers := argument.trim_prefix("--part=").split("/")
			part = Vector2i(numbers[0].to_int(), numbers[1].to_int())
	var number := 0
	for method in get_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("test_") and _runs(method_name):
			number += 1
			if number % part.y != part.x % part.y:
				continue
			_current = method_name
			var before := _checks
			await call(method_name)
			check(_checks > before, "made no checks")
			check(_errors.count == 0, "stopped by a script error")
			_errors.count = 0
	print("%s: %d checks, %d failed" % [get_script().resource_path, _checks, _failures])
	quit(1 if _failures > 0 else 0)


## Lets a test script that extends another leave out the other's tests.
func _runs(_method_name: String) -> bool:
	return true


func check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL %s: %s" % [_current, message])


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s: expected %s, got %s" % [message, expected, actual])
