extends Logger
## Counts the script errors of a run. Godot only prints them: the function they
## happen in stops, the checks after it never run, and without this a suite
## would still say ALL PASSED.
##
##   var _errors := ScriptErrors.watch()          # as the suite starts
##   _errors.add_to(_failures)                    # before it counts its failures

var _found: Array[String] = []
## Errors can come from other threads.
var _lock := Mutex.new()


## Starts counting. One per suite.
static func watch() -> Logger:
	var errors: Logger = new()
	OS.add_logger(errors)
	return errors


## Every script error so far is a failure of the suite.
func add_to(failures: Array[String]) -> void:
	_lock.lock()
	for line in _found:
		print("FAIL  a script error stopped a check   [%s]" % line)
		failures.append(line)
	_found.clear()
	_lock.unlock()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool,
		error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
	if error_type != ERROR_TYPE_SCRIPT:
		return
	_lock.lock()
	_found.append("%s:%d in %s: %s" % [file, line, function, rationale if rationale != "" else code])
	_lock.unlock()
