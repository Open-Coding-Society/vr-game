extends SceneTree
## Not a suite: one test that crashes, run by run_save_tests.gd to prove that a
## crash fails a suite. It ends the way every suite does.

const ScriptErrors := preload("res://tests/script_errors.gd")

var _errors := ScriptErrors.watch()
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _crashes()
	_errors.add_to(_failures)
	print("\n%s" % ("ALL PASSED" if _failures.is_empty() else "%d FAILED" % _failures.size()))
	quit(0 if _failures.is_empty() else 1)


func _crashes() -> void:
	var nothing = null
	nothing.no_such_thing()
	_failures.append("never reached")
