extends RefCounted
## What the game notes as it goes ("always log all the things": each fact as it happens, so a
## night can be checked from its log), kept quiet. Into each night's debug file, beside its
## transcript (logs/debug/, as logs/transcripts/), with the time it happened; on the console only
## what's worth watching a night by: the hourly light (it's ticking along), autoplay and the crew,
## the season, and where the night's files are (errors show there anyway). The owner's every
## step isn't noted at all any more (20 Nov). `-- --log-all` puts everything on the console too.

## Shown on the console as well as in the file.
const CONSOLE := ["Light", "Autoplay", "Season", "Night transcript", "Night stats saved", "Debug log", "Freeze"]
## Kept until tonight's file's open (a bar's first notes come before its first night).
const MOST_WAITING := 200

static var folder := ""  # where the files go ("": logs/debug/ in the project, from the editor; user:// otherwise). Tests set their own.
static var everything_to_console := false  # (-- --log-all)
static var printed: Array = []  # the console's last few lines (for the tests)
static var printed_most := 20  # ...how many (a test that waits a while keeps more: the night's noise pushed a note out on GitHub, 1 Dec)
static var _file: FileAccess
static var _waiting: Array = []
## The last note, with its time ("23:41:07  Faces: ..."), and what's being waited on (an AI call,
## a ComfyUI request: what -> since when, msec): what the game was last doing, for the watchdog
## (watchdog.gd) when the game freezes.
static var last_note := ""
static var waiting_on := {}
## Notes come from other threads too (Godot's errors, error_notes.gd; the watchdog).
static var _lock := Mutex.new()


## A note: what kind it is ("Regulars", "Light"...) and what happened.
static func say(kind: String, text: String) -> void:
	var line := "%s: %s" % [kind, text]
	var stamped := "%s  %s" % [Time.get_time_string_from_system(), line]
	_lock.lock()
	if everything_to_console or kind in CONSOLE:
		print(line)
		printed.append(line)
		if printed.size() > printed_most:
			printed.pop_front()
	last_note = stamped
	if _file != null:
		_file.store_line(stamped)
		_file.flush()
	elif _waiting.size() < MOST_WAITING:
		_waiting.append(stamped)
	_lock.unlock()


## Something's being waited on (an AI call, a ComfyUI request) until done() with the same words.
static func waiting(what: String) -> void:
	_lock.lock()
	waiting_on[what] = Time.get_ticks_msec()
	_lock.unlock()


static func done(what: String) -> void:
	_lock.lock()
	waiting_on.erase(what)
	_lock.unlock()


## What the game was last doing, in a line: the last note, and anything being waited on (and for
## how long).
static func doing_text() -> String:
	_lock.lock()
	var now := Time.get_ticks_msec()
	var waits: Array = []
	for what in waiting_on:
		waits.append("%s (%.0fs)" % [what, (now - int(waiting_on[what])) / 1000.0])
	var text := "last note: %s" % (last_note if last_note != "" else "none")
	if not waits.is_empty():
		text += "; waiting on " + ", ".join(PackedStringArray(waits))
	_lock.unlock()
	return text


## Tonight's file (visit.gd, as tonight's transcript starts): anything noted before it first.
## Its path, or "" if it couldn't be written.
static func start_night(bar_id: String, night: int) -> String:
	_lock.lock()
	_file = null
	_lock.unlock()
	var where := folder
	if where == "":
		where = "res://logs/debug/" if OS.has_feature("editor") else "user://logs/debug/"
	DirAccess.make_dir_recursive_absolute(where)
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "").replace(" ", "_").left(15)
	var path := where.path_join("%s_%s_night%d.txt" % [stamp, bar_id, night])
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	_lock.lock()
	_file = file
	for line in _waiting:
		_file.store_line(line)
	_waiting = []
	_file.flush()
	_lock.unlock()
	return path


## Whether the command line asks for everything on the console (`-- --log-all`).
static func from_args(args: PackedStringArray) -> void:
	everything_to_console = args.has("--log-all")
