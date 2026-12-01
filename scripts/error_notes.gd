extends Logger
## Godot's errors, always (not only in an autoplay batch: autoplay.gd keeps its own count for its
## summary): each one put in the night's notes as it happens (debug_log.gd, "Error", with the
## script's line), so a night's log says which moment it came from, and counted for tonight's
## stats (NightStats.errors: visit.gd hands it tonight() when it saves them). The same error
## over and over (one a frame) is noted the first few times, then only counted. Added by the
## Game autoload at startup. Errors can come from any thread, so it's all behind a lock.

const DebugLog = preload("res://scripts/debug_log.gd")

## Noted word for word this many times a night, then only counted.
const NOTED_EACH := 3
## Kept for the stats, word for word.
const KEPT := 10

var count := 0  # tonight's
var kept: Array = []  # tonight's first few
var _times := {}  # tonight: the error's text -> how many times
var _lock := Mutex.new()
var _noting := false  # (an error while noting one is counted, not noted)


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var where := "%s:%d, %s" % [file.get_file(), line, function]
	for trace in script_backtraces:  # (the script's line, not the engine's, when there is one)
		if trace.get_frame_count() > 0:
			where = "%s:%d, %s" % [trace.get_frame_file(0).get_file(), trace.get_frame_line(0), trace.get_frame_function(0)]
			break
	note("%s (%s)" % [rationale if rationale != "" else code, where])


func _log_message(_message: String, _error: bool) -> void:
	pass


## An error: counted, and noted unless it's been noted NOTED_EACH times tonight already.
func note(text: String) -> void:
	_lock.lock()
	count += 1
	var times := int(_times.get(text, 0)) + 1
	_times[text] = times
	if kept.size() < KEPT and times == 1:
		kept.append(text)
	var noting_already := _noting  # (counted, but not noted: an error while noting one)
	_noting = true
	_lock.unlock()
	if noting_already:
		return
	if times <= NOTED_EACH:
		DebugLog.say("Error", text + (" (noted %d times tonight: only counted from now on)" % times if times == NOTED_EACH else ""))
	_lock.lock()
	_noting = false
	_lock.unlock()


## Tonight's, for the stats: {"count", "kept" (the first few, word for word), "repeated" (an
## error said more than once -> how many times)}.
func tonight() -> Dictionary:
	_lock.lock()
	var repeated := {}
	for text in _times:
		if int(_times[text]) > 1:
			repeated[text] = int(_times[text])
	var found := {"count": count, "kept": kept.duplicate(), "repeated": repeated}
	_lock.unlock()
	return found


## A new night: counted afresh.
func start_night() -> void:
	_lock.lock()
	count = 0
	kept = []
	_times = {}
	_lock.unlock()
