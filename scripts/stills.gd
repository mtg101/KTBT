extends Node
## Stills, for Claude to see the game (-- --stills, or --stills=SECONDS between them; 0.5 by
## default): the whole window as it's drawn (the tent, the desk, the captions, the TV screens
## between the night's parts) saved as a picture every so often, at half size, into
## logs/stills/<when>/ (user://logs/stills/ outside the editor), named in order with the night's
## clock (or the screen's name before and after the night); and every SHEET_OF of them a contact
## sheet (sheet_NNNN.png: a grid, left to right, top to bottom), to look over a stretch at a glance
## and open single stills only where something's off. At most MOST a run, then it stops (the disk).
## Godot draws nothing while minimized (or headless), so with --minimized it doesn't start, and
## says so: a run with stills opens in front. Saved on a thread of its own, in order, so it doesn't
## hitch what it's watching; at the end (the game quitting) what's queued is saved and the last
## sheet made, however few. Noted in the launch's and the night's notes (Kind "Stills").
## --stills-full saves them at the window's own size (1920 x 1080), for the store page's screenshots
## and cover (docs/release/): a few MB each, so with a longer gap (--stills=3).

const DebugLog = preload("res://scripts/debug_log.gd")

const EVERY := 0.5  # real seconds between stills, by default
const SHORTEST := 0.1  # ...and the shortest asked for that's taken (one a frame or two)
const SCALE := 0.5  # stills at half the window's size (1920 x 1080: 960 x 540)
const SHEET_OF := 16  # stills to a contact sheet (4 x 4)
const SHEET_COLUMNS := 4
const THUMB := Vector2i(480, 270)  # each still on a sheet (a sheet's 1920 x 1080)
const MOST := 1200  # stills a run, at most (10 minutes at two a second: a few hundred MB)

var every := EVERY
var scale := SCALE  # (1.0 with --stills-full)
var folder := ""
var taken := 0
var _wait := 0.0
var _busy := false
var _thread: Thread = null  # saving them, in order (_saving)
var _mutex := Mutex.new()
var _ready_to_save := Semaphore.new()
var _queue: Array = []  # [image, path, index] waiting to be saved (under _mutex)
var _ending := false  # (under _mutex) the game's quitting: save what's queued and stop
var _smalls: Array[Image] = []  # (the thread's) the half-size stills for the sheet being filled
var _sheets := 0  # (the thread's) sheets made


## The seconds between stills the command line asks for (--stills, --stills=SECONDS), or 0.0: none.
## A number that isn't one, or too short, gets the default or the shortest.
static func every_from(args: PackedStringArray) -> float:
	for arg in args:
		if arg == "--stills":
			return EVERY
		if arg.begins_with("--stills="):
			var text := arg.trim_prefix("--stills=")
			if not text.is_valid_float():
				return EVERY
			return maxf(text.to_float(), SHORTEST)
	return 0.0


## Whether the command line asks for full-size stills (--stills-full).
static func full_from(args: PackedStringArray) -> bool:
	return args.has("--stills-full")


## A still's file name: in order, then the night's clock ("21-34") or the screen's name.
static func still_name(index: int, clock: Variant, screen: String) -> String:
	var where := screen.validate_filename().to_lower()
	if clock != null:
		var minutes := int(clock) % (24 * 60)
		@warning_ignore("integer_division")
		where = "%02d-%02d" % [minutes / 60, minutes % 60]
	return "%05d_%s.png" % [index, where if where != "" else "game"]


## A contact sheet of up to SHEET_OF stills: a grid, left to right, top to bottom, each THUMB.
static func sheet(images: Array[Image]) -> Image:
	@warning_ignore("integer_division")
	var rows := maxi(1, (mini(images.size(), SHEET_OF) + SHEET_COLUMNS - 1) / SHEET_COLUMNS)
	var out := Image.create(THUMB.x * SHEET_COLUMNS, THUMB.y * rows, false, Image.FORMAT_RGB8)
	for i in mini(images.size(), SHEET_OF):
		var thumb: Image = images[i].duplicate()
		thumb.convert(Image.FORMAT_RGB8)
		thumb.resize(THUMB.x, THUMB.y, Image.INTERPOLATE_BILINEAR)
		@warning_ignore("integer_division")
		var row := i / SHEET_COLUMNS
		out.blit_rect(thumb, Rect2i(Vector2i.ZERO, THUMB), Vector2i((i % SHEET_COLUMNS) * THUMB.x, row * THUMB.y))
	return out


## Starts taking them, every so many seconds, into a new folder; false (and said) if it can't.
func begin(seconds: float, minimized: bool) -> bool:
	if minimized or DisplayServer.get_name() == "headless":
		DebugLog.say("Stills", "not taken: nothing's drawn %s" % ("while minimized (leave out --minimized for stills)" if minimized else "headless"))
		return false
	every = seconds
	var base := "res://logs/stills/" if OS.has_feature("editor") else "user://logs/stills/"
	if not start_saving(base + Time.get_datetime_string_from_system(false, true).replace(":", "-").replace(" ", "_") + "/"):
		DebugLog.say("Stills", "not taken: couldn't make %s" % ProjectSettings.globalize_path(folder))
		return false
	DebugLog.say("Stills", "one every %.1f s%s into %s (at most %d; a contact sheet every %d)" % [every, ", full size" if scale >= 1.0 else "", ProjectSettings.globalize_path(folder), MOST, SHEET_OF])
	return true


## The folder made and the saving thread started (begin's; the tests' with a folder of their own).
func start_saving(into: String) -> bool:
	folder = into
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return false
	_thread = Thread.new()
	_thread.start(_saving)
	return true


func _process(delta: float) -> void:
	if folder == "" or _busy or taken >= MOST:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = every
	_take()


func _take() -> void:
	_busy = true
	await RenderingServer.frame_post_draw  # (the frame as drawn)
	var image := get_viewport().get_texture().get_image()
	_busy = false
	if image == null or image.is_empty():
		return
	var scene := get_tree().current_scene
	var clock: Variant = null
	if scene != null and bool(scene.get("_night_open")) and scene.get("_clock") != null:
		clock = scene.get("_clock")
	var screen := ""
	if scene != null:
		screen = str(scene.name)
	add_still(image, clock, screen)


## A still queued to be saved (the window's as drawn, or the tests'), with its clock or screen.
func add_still(image: Image, clock: Variant, screen: String) -> void:
	taken += 1
	_mutex.lock()
	_queue.append([image, folder + still_name(taken, clock, screen), taken])
	_mutex.unlock()
	_ready_to_save.post()
	if taken % SHEET_OF == 0:
		@warning_ignore("integer_division")
		DebugLog.say("Stills", "sheet %d: stills %d to %d" % [taken / SHEET_OF, taken - SHEET_OF + 1, taken])
	if taken >= MOST:
		DebugLog.say("Stills", "stopped at %d (the most a run)" % MOST)


func _exit_tree() -> void:
	finish()


## The end (the game quitting): what's queued saved, and the last sheet, however few.
func finish() -> void:
	if _thread == null:
		return
	_mutex.lock()
	_ending = true
	_mutex.unlock()
	_ready_to_save.post()
	_thread.wait_to_finish()
	_thread = null
	if not _smalls.is_empty():
		_sheets += 1
		sheet(_smalls).save_png(folder + "sheet_%04d.png" % _sheets)
		_smalls = []
	DebugLog.say("Stills", "%d taken, %d contact sheets, in %s" % [taken, _sheets, ProjectSettings.globalize_path(folder)])


## The saving thread: each still at its scale (half, or full), in order, and a sheet each SHEET_OF.
func _saving() -> void:
	while true:
		_ready_to_save.wait()
		_mutex.lock()
		var next: Array = _queue.pop_front() if not _queue.is_empty() else []
		var stop := _ending and _queue.is_empty() and next.is_empty()
		var ending := _ending
		_mutex.unlock()
		if stop:
			return
		if next.is_empty():
			continue
		var small: Image = next[0]
		if scale < 1.0:
			small.resize(int(small.get_width() * scale), int(small.get_height() * scale), Image.INTERPOLATE_BILINEAR)
		small.save_png(next[1])
		_smalls.append(small)
		if _smalls.size() >= SHEET_OF:
			_sheets += 1
			sheet(_smalls).save_png(folder + "sheet_%04d.png" % _sheets)
			_smalls = []
		if ending:
			_ready_to_save.post()  # (each still has its post; at the end, the end's post may have been spent on one, so go round again to stop)
