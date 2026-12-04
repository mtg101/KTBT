extends Node
## The AI voices (PLAN's Voices): with Reading pauses on, every line's said by Kokoro, a local
## voice model on the CPU, served by tools/kokoro_server.py on Kokoro's own Python (its folder
## from ai_settings.cfg's kokoro, or tools/kokoro_path.txt's line: TOOLCHAIN.md 6c). The tent
## (visit.gd) makes one: start() when a line's first wanted (lines babble until it answers), ask()
## for a line's audio while it waits its turn, play() it when it comes up, as loud as the camera
## says (set_db as the camera moves), through the Spoken bus (into Voices: its tick box and slider).
## One line's made at a time. The service stops when the tent goes, and stops itself if the game's
## gone. Off headless (the tests: Hooks.fake_voice makes silent lines instead).

const AiSettings = preload("res://scripts/ai/ai_settings.gd")
const PortraitMaker = preload("res://scripts/ai/portrait_maker.gd")
const Babble = preload("res://scripts/sound/babble.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const Hooks = preload("res://scripts/test_hooks.gd")

const PORT := 8197
const URL := "http://127.0.0.1:8197"
const BUS := "Spoken"
const PATH_FILE := "res://tools/kokoro_path.txt"  # (this PC's own: not in git)
const SERVER := "res://tools/kokoro_server.py"
const START_SECONDS := 60.0
const SAY_SECONDS := 30.0
const FAILS_TO_GIVE_UP := 3  # lines failed in a row: the service is given up on tonight
const KEEP := 40  # lines' audio kept at most, the oldest dropped (a line asked for and never shown)

## Test hook (as Babble's): false plays nothing (the lines are still counted).
static var make_sound := true

## "off" (not started), "starting", "ready" or "failed" (said once in the notes; babble from then).
var state := "off"
var last_error := ""
## Tonight's: "voiced" (lines said), "seconds" (of speech), "made" (lines made), "made_ms" (the
## making, in all), "waited", "waited_ms" (lines that waited their turn for their voice), "late"
## (not made in time: babbled), "failed", "start_ms", "on camera", "the wide shot", "off camera".
## The tent points it at its night's stats (NightStats.sound["spoken"]).
var counts := {}
var _pid := 0
var _started := false
var _lines := {}  # line key -> {} while it's being made, {"stream", "seconds"} once it is
var _order: Array = []  # line keys asked for, oldest first
var _queue: Array = []  # [line key, the request's body], waiting to be made
var _making := false
var _fails := 0
var _playing := {}  # speaker key -> their AudioStreamPlayer
var _until := {}  # speaker key -> when their line ends (real seconds)


## The Kokoro folder: the setting, else tools/kokoro_path.txt's line; "" if neither names one with
## its Python and model in it.
static func kokoro_folder() -> String:
	var chosen := str(AiSettings.load_settings().get("kokoro", ""))
	if chosen.strip_edges() == "" and FileAccess.file_exists(PATH_FILE):
		chosen = FileAccess.get_file_as_string(PATH_FILE)
	chosen = PortraitMaker.clean_path(chosen)
	if chosen == "" or not FileAccess.file_exists(chosen.path_join("python/python.exe")) or not FileAccess.file_exists(chosen.path_join("models/kokoro-v1.0.onnx")):
		return ""
	return chosen


## Starts the service (once: later calls do nothing), and waits for it to answer: state "ready",
## or "failed" with last_error said in the notes.
func start() -> void:
	if state != "off":
		return
	state = "starting"
	if Hooks.fake_voice >= 0.0:
		counts["fake"] = true
		state = "ready"
		return
	if not Hooks.voice_service:
		_fail("not in tests")
		return
	if DisplayServer.get_name() == "headless":
		_fail("headless")
		return
	if str(AiSettings.load_settings().get("voices", "auto")) == "off":
		_fail("off in ai_settings.cfg")
		return
	var since := Time.get_ticks_msec()
	if await _answers():
		DebugLog.say("Voices", "Kokoro's already running: using it (and leaving it running)")
		state = "ready"
		return
	var folder := kokoro_folder()
	if folder == "":
		_fail("can't find Kokoro: its folder goes in ai_settings.cfg's kokoro, or on one line in tools/kokoro_path.txt (TOOLCHAIN.md 6c)")
		return
	if OS.get_name() != "Windows":
		_fail("it's only started on Windows")
		return
	var logs := ProjectSettings.globalize_path("res://logs/" if OS.has_feature("editor") else "user://logs/")
	DirAccess.make_dir_recursive_absolute(logs)
	var starter := ProjectSettings.globalize_path("user://start_kokoro.bat")
	var file := FileAccess.open(starter, FileAccess.WRITE)
	if file == null:
		_fail("couldn't write %s" % starter)
		return
	file.store_string(start_line(folder, ProjectSettings.globalize_path(SERVER), OS.get_process_id(), logs))
	file.close()
	_pid = OS.create_process("cmd.exe", ["/c", starter.replace("/", "\\")])
	if _pid <= 0:
		_fail("couldn't start Kokoro from %s" % folder)
		return
	_started = true
	DebugLog.say("Voices", "started Kokoro (from %s, process %d)" % [folder, _pid])
	while Time.get_ticks_msec() - since < START_SECONDS * 1000:
		await get_tree().create_timer(0.5).timeout
		if not is_inside_tree():
			return
		if await _answers():
			counts["start_ms"] = Time.get_ticks_msec() - since
			DebugLog.say("Voices", "Kokoro answering after %.1f seconds" % (int(counts["start_ms"]) / 1000.0))
			state = "ready"
			return
		if not OS.is_process_running(_pid):
			_started = false
			_fail("Kokoro stopped while starting (see logs/kokoro_errors.log)")
			return
	_kill()
	_fail("Kokoro didn't answer within %d seconds (see logs/kokoro_errors.log)" % START_SECONDS)


## The batch file that starts the service: Kokoro's Python, the server, the game's process (it
## stops itself when that's gone), its notes and errors into the logs.
static func start_line(folder: String, server: String, parent: int, logs: String) -> String:
	return "@echo off\r\n\"%s\" \"%s\" --kokoro \"%s\" --port %d --parent %d --log \"%s\" 2> \"%s\"\r\n" % [
		folder.path_join("python/python.exe").replace("/", "\\"), server.replace("/", "\\"), folder.replace("/", "\\"), PORT, parent,
		(logs + "kokoro.log").replace("/", "\\"), (logs + "kokoro_errors.log").replace("/", "\\")]


## Asks for a line's audio (once: asked again, nothing): pieces, its words for the voice
## (KoreanSounds.pieces); blend and speed, the speaker's (Voices.spoken, spoken_speed). Made in
## turn, one at a time; soon: wanted now (a line that doesn't wait its turn), so made next.
func ask(line_key: String, pieces: Array, blend: Dictionary, speed: float, soon := false) -> void:
	if state != "ready" or _lines.has(line_key):
		return
	_lines[line_key] = {}
	_order.append(line_key)
	while _order.size() > KEEP:
		_lines.erase(_order.pop_front())
	if Hooks.fake_voice >= 0.0:
		_lines[line_key] = {"stream": silence(Hooks.fake_voice), "seconds": Hooks.fake_voice}
		counts["made"] = int(counts.get("made", 0)) + 1
		return
	var job := [line_key, JSON.stringify({"pieces": pieces, "blend": blend, "speed": speed})]
	if soon:
		_queue.push_front(job)
	else:
		_queue.append(job)
	_make_next()


## Whether a line's been asked for, and whether it's made.
func asked(line_key: String) -> bool:
	return _lines.has(line_key)


func made(line_key: String) -> bool:
	return (_lines.get(line_key, {}) as Dictionary).has("stream")


## A line given up on (not made in time: babbled instead): not made after all.
func drop(line_key: String) -> void:
	_lines.erase(line_key)
	_order.erase(line_key)


## Waits (up to seconds) for a line asked for to be made: whether it is. Counted ("waited").
func wait_for(line_key: String, seconds: float) -> bool:
	if made(line_key) or not asked(line_key):
		return made(line_key)
	var since := Time.get_ticks_msec()
	while Time.get_ticks_msec() - since < seconds * 1000.0 and asked(line_key) and not made(line_key):
		await get_tree().process_frame
		if not is_inside_tree():
			return false
	counts["waited"] = int(counts.get("waited", 0)) + 1
	counts["waited_ms"] = int(counts.get("waited_ms", 0)) + Time.get_ticks_msec() - since
	return made(line_key)


## Plays a made line in the speaker's voice (their last line cut short), db loud: its seconds,
## or 0 if it isn't made. heard: "on camera", "the wide shot" or "off camera", for the counts.
func play(speaker_key: String, line_key: String, db: float, heard: String) -> float:
	var line: Dictionary = _lines.get(line_key, {})
	if not line.has("stream"):
		return 0.0
	_lines.erase(line_key)
	_order.erase(line_key)
	var seconds := float(line["seconds"])
	counts["voiced"] = int(counts.get("voiced", 0)) + 1
	counts["seconds"] = snappedf(float(counts.get("seconds", 0.0)) + seconds, 0.1)
	counts[heard] = int(counts.get(heard, 0)) + 1
	_stop_speaker(speaker_key)
	_until[speaker_key] = Time.get_ticks_msec() / 1000.0 + seconds
	if make_sound:
		var player := AudioStreamPlayer.new()
		player.name = "Spoken_" + speaker_key.validate_node_name()
		player.bus = BUS
		player.stream = line["stream"]
		player.volume_db = db
		add_child(player)
		player.finished.connect(player.queue_free)
		player.play()
		_playing[speaker_key] = player
	return seconds


## Whether someone's line is still being said.
func speaking(speaker_key: String) -> bool:
	return Time.get_ticks_msec() / 1000.0 < float(_until.get(speaker_key, -INF))


## Who's being heard now (speaker keys).
func speakers() -> Array:
	return _until.keys().filter(func(key): return speaking(key))


## The seconds until the last line playing ends (0 when none is).
func seconds_left() -> float:
	var now := Time.get_ticks_msec() / 1000.0
	var most := 0.0
	for key in _until:
		most = maxf(most, float(_until[key]) - now)
	return most


## Their line turned up or down as the camera moves (it carries on).
func set_db(speaker_key: String, db: float) -> void:
	var player: Variant = _playing.get(speaker_key, null)
	if player != null and is_instance_valid(player):
		(player as AudioStreamPlayer).volume_db = db


## A silent line this long (the tests', with Hooks.fake_voice).
static func silence(seconds: float) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 24000
	var data := PackedByteArray()
	data.resize(int(seconds * 24000.0) * 2)
	wav.data = data
	return wav


## A line's audio from the service's answer: 16-bit mono samples at its rate.
static func stream_of(samples: PackedByteArray, rate: int) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = samples
	return wav


## A header's value from an HTTP answer's ("X-Sample-Rate: 24000"), or "".
static func header(headers: PackedStringArray, key: String) -> String:
	for line in headers:
		if line.to_lower().begins_with(key.to_lower() + ":"):
			return line.substr(key.length() + 1).strip_edges()
	return ""


func _ready() -> void:
	_bus()


func _exit_tree() -> void:
	_kill()


func _stop_speaker(speaker_key: String) -> void:
	var player: Variant = _playing.get(speaker_key, null)
	if player != null and is_instance_valid(player):
		(player as AudioStreamPlayer).stop()
		(player as AudioStreamPlayer).queue_free()
	_playing.erase(speaker_key)


## Makes the lines waiting, one at a time, oldest first (one wanted soon first; a line dropped
## meanwhile is skipped).
func _make_next() -> void:
	if _making:
		return
	_making = true
	while not _queue.is_empty() and is_inside_tree() and state == "ready":
		var job: Array = _queue.pop_front()
		var key := str(job[0])
		if not _lines.has(key):
			continue
		var reply := await _request("/say", HTTPClient.METHOD_POST, str(job[1]), SAY_SECONDS)
		if not is_inside_tree():
			return
		if reply[0] and _lines.has(key):
			var rate := int(header(reply[2], "X-Sample-Rate"))
			var samples: PackedByteArray = reply[3]
			var seconds := samples.size() / 2.0 / float(maxi(rate, 1))
			_lines[key] = {"stream": stream_of(samples, rate), "seconds": seconds}
			counts["made"] = int(counts.get("made", 0)) + 1
			counts["made_ms"] = int(counts.get("made_ms", 0)) + int(header(reply[2], "X-Took-Ms"))
			_fails = 0
		elif not reply[0]:
			_lines.erase(key)
			counts["failed"] = int(counts.get("failed", 0)) + 1
			_fails += 1
			DebugLog.say("Voices", "Kokoro couldn't say a line (HTTP %d): it's babbled" % int(reply[1]))
			if _fails >= FAILS_TO_GIVE_UP:
				_kill()
				_fail("%d lines failed in a row" % _fails)
	_making = false


func _answers() -> bool:
	var reply := await _request("/health", HTTPClient.METHOD_GET, "", 2.0)
	return reply[0]


## [ok (HTTP 200), the HTTP code, the headers, the body].
func _request(path: String, method: HTTPClient.Method, body: String, seconds: float) -> Array:
	var http := HTTPRequest.new()
	http.timeout = seconds
	add_child(http)
	var headers := PackedStringArray(["Content-Type: application/json"]) if method == HTTPClient.METHOD_POST else PackedStringArray()
	if http.request(URL + path, headers, method, body) != OK:
		http.queue_free()
		return [false, 0, PackedStringArray(), PackedByteArray()]
	var waiting := "Kokoro (%s)" % path
	DebugLog.waiting(waiting)  # (what a freeze note says it was waiting on: watchdog.gd)
	var result: Array = await http.request_completed
	DebugLog.done(waiting)
	http.queue_free()
	return [result[0] == HTTPRequest.RESULT_SUCCESS and result[1] == 200, result[1], result[2], result[3]]


func _kill() -> void:
	if not _started:
		return
	_started = false
	if OS.get_name() == "Windows":
		OS.execute("taskkill", ["/PID", str(_pid), "/T", "/F"])
	DebugLog.say("Voices", "stopped Kokoro")


func _fail(why: String) -> void:
	state = "failed"
	last_error = why
	counts["off"] = why
	DebugLog.say("Voices", "no AI voices tonight (%s): babble instead" % why)


## The Spoken bus: the AI voices play through it, and it plays into Voices (their tick box and
## slider). Made after Voices (a bus only sends to one before it).
static func _bus() -> int:
	Babble._bus()
	var index := AudioServer.get_bus_index(BUS)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, BUS)
		AudioServer.set_bus_send(index, Babble.BUS)
	return index
