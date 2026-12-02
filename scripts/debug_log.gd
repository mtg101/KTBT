extends RefCounted
## What the game notes as it goes ("always log all the things": each fact as it happens, so a
## night can be checked from its log), kept quiet. Into each night's debug file, beside its
## transcript (logs/debug/, as logs/transcripts/), with the time it happened; on the console only
## what's worth watching a night by: the hourly light (it's ticking along), autoplay and the crew,
## the season, and where the night's files are (errors show there anyway). The owner's every
## step isn't noted at all any more (20 Nov). `-- --log-all` puts everything on the console too.
## Before a night's file opens (the title screen, a bar opening) and after going back to the title,
## the notes go into the launch file (start_launch: logs/debug/<when>_launch.txt), so the focus,
## the sound and the settings can be checked from the moment the game starts (PLAN.md, 2 Dec).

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
static var _launch_path := ""  # this run's launch file ("" for none: the tests)
static var _in_launch := false  # the notes going into it now (no night's file open)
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
	if (_file == null or _in_launch) and _waiting.size() < MOST_WAITING:
		_waiting.append(stamped)  # (in the launch file too: kept for the night's file, which starts with the bar's first notes)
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
	var where := _where()
	var path := where.path_join("%s_%s_night%d.txt" % [_stamp(), bar_id, night])
	_lock.lock()
	if _in_launch and _file != null:  # (the launch file says where the notes went)
		_file.store_line("%s  Debug log: the night's notes go on in %s" % [Time.get_time_string_from_system(), path.get_file()])
		_file.flush()
	_file = null
	_in_launch = false
	_lock.unlock()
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


## The launch file (Game, as the game starts): every note from now until a night's file opens
## (anything noted before it first). Its path, or "" if it couldn't be written.
static func start_launch() -> String:
	var path := _where().path_join("%s_launch.txt" % _stamp())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	_lock.lock()
	_file = file
	_launch_path = path
	_in_launch = true
	for line in _waiting:
		_file.store_line(line)
	_file.flush()
	_lock.unlock()
	return path


## Back at the title (Game.back_to_title): the notes go on in the launch file again, after the
## night's. False if there's no launch file (the tests) or it couldn't be opened.
static func back_to_launch() -> bool:
	if _launch_path == "":
		return false
	var file := FileAccess.open(_launch_path, FileAccess.READ_WRITE)
	if file == null:
		return false
	file.seek_end()
	_lock.lock()
	_file = file
	_in_launch = true
	_waiting = []
	_lock.unlock()
	return true


## A bar's opening (Game.new_bar, open_bar): what's waiting for the night's file starts here, not
## with the title screen's notes (they're in the launch file).
static func bar_opening() -> void:
	_lock.lock()
	_waiting = []
	_lock.unlock()


## Where the launch file is ("" for none), and whether the notes are going into it now.
static func launch_path() -> String:
	return _launch_path


static func in_launch() -> bool:
	return _in_launch


## The folder the files go in (made if it isn't there).
static func _where() -> String:
	var where := folder
	if where == "":
		where = "res://logs/debug/" if OS.has_feature("editor") else "user://logs/debug/"
	DirAccess.make_dir_recursive_absolute(where)
	return where


static func _stamp() -> String:
	return Time.get_datetime_string_from_system(false, true).replace(":", "").replace(" ", "_").left(15)


## Whether the command line asks for everything on the console (`-- --log-all`).
static func from_args(args: PackedStringArray) -> void:
	everything_to_console = args.has("--log-all")
