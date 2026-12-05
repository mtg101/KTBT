extends Node
## The AI voices (PLAN's Voices): with Reading pauses on, every line's said by MOSS-TTS-Nano, a
## small local voice model on the CPU that speaks Korean as well as English, served by
## tools/voices_server.py on MOSS's own Python (its folder from ai_settings.cfg's moss, or
## tools/moss_path.txt's line: TOOLCHAIN.md 6d). Each speaker's voice is copied from one of the
## clips in voices/clips/ (Voices.spoken), sped up to the Voice speed setting. The tent
## (visit.gd) makes one: start() when a line's first wanted (lines babble until it answers), ask()
## for a line's audio while it waits its turn, its sound coming in as the service makes it (the
## first in a third of a second), play() it when it comes up (once START_AHEAD seconds are in: the
## rest's fed in as it comes), as loud as the camera says (set_db as the camera moves), through the
## Spoken bus (into Voices: its tick box and slider). One line's made at a time. The service stops
## when the tent goes, and stops itself if the game's gone. Off headless (the tests:
## Hooks.fake_voice makes silent lines instead).

const AiSettings = preload("res://scripts/ai/ai_settings.gd")
const PortraitMaker = preload("res://scripts/ai/portrait_maker.gd")
const Babble = preload("res://scripts/sound/babble.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const Hooks = preload("res://scripts/test_hooks.gd")

const PORT := 8197
const URL := "http://127.0.0.1:8197"
const BUS := "Spoken"
const PATH_FILE := "res://tools/moss_path.txt"  # (this PC's own: not in git)
const SERVER := "res://tools/voices_server.py"
const START_SECONDS := 60.0
const SAY_SECONDS := 30.0
const FAILS_TO_GIVE_UP := 3  # lines failed in a row: the service is given up on tonight
const KEEP := 40  # lines asked for at most, the oldest dropped (a line asked for and never shown)
const RATE := 24000  # the service's samples a second
const START_AHEAD := 0.3  # seconds of a line come in before it can start (it's made about as fast as it plays, in small chunks: 5 Dec)
const BUFFER := 0.5  # seconds fed to the player ahead of what's heard
const DRY := 0.02  # seconds left to play counted as none
const MORE_TO_COME := 0.3  # seconds allowed for a line still being made, beyond what's come in

## Test hook (as Babble's): false plays nothing (the lines are still counted, as if played).
static var make_sound := true

## "off" (not started), "starting", "ready" or "failed" (said once in the notes; babble from then).
var state := "off"
var last_error := ""
## Tonight's: "voiced" (lines said), "seconds" (of speech), "made" (lines made), "made_ms" (the
## making, in all), "first_ms" (till each one's first sound came, in all), "waited", "waited_ms"
## (lines that waited their turn for their voice), "late" (not made in time: babbled), "failed",
## "start_ms", "on camera", "the wide shot", "off camera", "stalled" (a line that ran dry while
## it was being made: a pause mid-line), "stalled_ms" (those pauses, in all), "speed" (the Voice speed).
## The tent points it at its night's stats (NightStats.sound["spoken"]).
var counts := {}
var _pid := 0
var _started := false
var _lines := {}  # line key -> {"key", "bytes" (its sound so far), "rate", "done", "dropped", "first_ms"}
var _order: Array = []  # line keys asked for, oldest first
var _queue: Array = []  # [line key, the request's body], waiting to be made
var _making := false
var _fails := 0
var _saying := {}  # speaker key -> {"line", "fed" (samples given the player), "ahead" (seconds fed, not yet heard), "room", "player", "playback", "dry"}
var _last_end_ms := -1  # when the last line said ended


## The MOSS folder: the setting, else tools/moss_path.txt's line; "" if neither names one with
## its Python and code in it.
static func moss_folder() -> String:
	var chosen := str(AiSettings.load_settings().get("moss", ""))
	if chosen.strip_edges() == "" and FileAccess.file_exists(PATH_FILE):
		chosen = FileAccess.get_file_as_string(PATH_FILE)
	chosen = PortraitMaker.clean_path(chosen)
	if chosen == "" or not FileAccess.file_exists(chosen.path_join("python/python.exe")) or not FileAccess.file_exists(chosen.path_join("repo/onnx_tts_runtime.py")):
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
		DebugLog.say("Voices", "the voices' service is already running: using it (and leaving it running)")
		state = "ready"
		return
	var folder := moss_folder()
	if folder == "":
		_fail("can't find MOSS: its folder goes in ai_settings.cfg's moss, or on one line in tools/moss_path.txt (TOOLCHAIN.md 6d)")
		return
	if OS.get_name() != "Windows":
		_fail("it's only started on Windows")
		return
	var logs := ProjectSettings.globalize_path("res://logs/" if OS.has_feature("editor") else "user://logs/")
	DirAccess.make_dir_recursive_absolute(logs)
	var starter := ProjectSettings.globalize_path("user://start_voices.bat")
	var file := FileAccess.open(starter, FileAccess.WRITE)
	if file == null:
		_fail("couldn't write %s" % starter)
		return
	file.store_string(start_line(folder, ProjectSettings.globalize_path(SERVER), OS.get_process_id(), logs))
	file.close()
	_pid = OS.create_process("cmd.exe", ["/c", starter.replace("/", "\\")])
	if _pid <= 0:
		_fail("couldn't start MOSS from %s" % folder)
		return
	_started = true
	DebugLog.say("Voices", "started MOSS (from %s, process %d)" % [folder, _pid])
	while Time.get_ticks_msec() - since < START_SECONDS * 1000:
		await get_tree().create_timer(0.5).timeout
		if not is_inside_tree():
			return
		if await _answers():
			counts["start_ms"] = Time.get_ticks_msec() - since
			DebugLog.say("Voices", "MOSS answering after %.1f seconds" % (int(counts["start_ms"]) / 1000.0))
			state = "ready"
			return
		if not OS.is_process_running(_pid):
			_started = false
			_fail("MOSS stopped while starting (see logs/voices_errors.log)")
			return
	_kill()
	_fail("MOSS didn't answer within %d seconds (see logs/voices_errors.log)" % START_SECONDS)


## The batch file that starts the service: MOSS's Python, the server, the game's process (it
## stops itself when that's gone), its notes and errors into the logs.
static func start_line(folder: String, server: String, parent: int, logs: String) -> String:
	return "@echo off\r\n\"%s\" \"%s\" --moss \"%s\" --port %d --parent %d --log \"%s\" 2> \"%s\"\r\n" % [
		folder.path_join("python/python.exe").replace("/", "\\"), server.replace("/", "\\"), folder.replace("/", "\\"), PORT, parent,
		(logs + "voices.log").replace("/", "\\"), (logs + "voices_errors.log").replace("/", "\\")]


## Asks for a line's audio (once: asked again, nothing): text, its words for the voice (its Korean
## in Hangul: KoreanWords.for_voice); voice and speed, the speaker's clip and pace (Voices.spoken,
## spoken_speed). Made in turn, one at a time, its sound coming in as it's made; soon: wanted now
## (a line that doesn't wait its turn), so made next.
func ask(line_key: String, text: String, voice: String, speed: float, soon := false) -> void:
	if state != "ready" or _lines.has(line_key):
		return
	_lines[line_key] = {"key": line_key, "bytes": PackedByteArray(), "rate": RATE, "done": false, "dropped": false}
	_order.append(line_key)
	while _order.size() > KEEP:
		_lines.erase(_order.pop_front())
	if Hooks.fake_voice >= 0.0:
		_lines[line_key]["bytes"] = silence_bytes(Hooks.fake_voice)
		_lines[line_key]["done"] = true
		counts["made"] = int(counts.get("made", 0)) + 1
		return
	var job := [line_key, JSON.stringify({"text": text, "voice": voice, "speed": speed})]
	if soon:
		_queue.push_front(job)
	else:
		_queue.append(job)
	_make_next()


## How many lines are waiting to be made (for the notes).
func queued() -> int:
	return _queue.size()


## Whether a line's been asked for, and whether it's made: enough of its sound come in to start it
## (START_AHEAD seconds, or all of it).
func asked(line_key: String) -> bool:
	return _lines.has(line_key)


func made(line_key: String) -> bool:
	var line: Dictionary = _lines.get(line_key, {})
	if line.is_empty():
		return false
	var have: int = line["bytes"].size()
	return have >= int(START_AHEAD * float(line["rate"])) * 2 or (bool(line["done"]) and have > 0)


## A line given up on (not made in time: babbled instead): not made after all (its making stopped).
func drop(line_key: String) -> void:
	if _lines.has(line_key):
		_lines[line_key]["dropped"] = true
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


## Plays a made line in the speaker's voice (their last line cut short), db loud, its sound fed in
## as it comes (_process): how long it'll be at least (its sound in so far), or 0 if it isn't made.
## heard: "on camera", "the wide shot" or "off camera", for the counts.
func play(speaker_key: String, line_key: String, db: float, heard: String) -> float:
	if not made(line_key):
		return 0.0
	var line: Dictionary = _lines[line_key]
	_lines.erase(line_key)
	_order.erase(line_key)
	counts["voiced"] = int(counts.get("voiced", 0)) + 1
	counts[heard] = int(counts.get(heard, 0)) + 1
	_stop_speaker(speaker_key)
	var saying := {"line": line, "fed": 0, "ahead": 0.0, "room": 0, "player": null, "playback": null, "dry": false}
	if make_sound:
		var generator := AudioStreamGenerator.new()
		generator.mix_rate = float(line["rate"])
		generator.buffer_length = BUFFER
		var player := AudioStreamPlayer.new()
		player.name = "Spoken_" + speaker_key.validate_node_name()
		player.bus = BUS
		player.stream = generator
		player.volume_db = db
		add_child(player)
		player.play()
		saying["player"] = player
		saying["playback"] = player.get_stream_playback()
		saying["room"] = (saying["playback"] as AudioStreamGeneratorPlayback).get_frames_available()
	_saying[speaker_key] = saying
	_feed(speaker_key, 0.0)
	return seconds_left_of(speaker_key)


## Whether someone's line is still being said.
func speaking(speaker_key: String) -> bool:
	return _saying.has(speaker_key)


## Who's being heard now (speaker keys).
func speakers() -> Array:
	return _saying.keys()


## How long someone's line has left that's known (real seconds): what's queued to play and what's
## come in after it; a line still being made has more to come (a little allowed for).
func seconds_left_of(speaker_key: String) -> float:
	if not _saying.has(speaker_key):
		return 0.0
	var saying: Dictionary = _saying[speaker_key]
	var line: Dictionary = saying["line"]
	@warning_ignore("integer_division")
	var unfed: int = line["bytes"].size() / 2 - int(saying["fed"])
	var left := float(saying["ahead"]) + unfed / float(line["rate"])
	return left if bool(line["done"]) else left + MORE_TO_COME


## The seconds until the last line playing ends that's known (0 when none is).
func seconds_left() -> float:
	var most := 0.0
	for key in _saying:
		most = maxf(most, seconds_left_of(key))
	return most


## How long since the last line said ended (real seconds; INF before any): the next waits a moment.
func quiet_for() -> float:
	if not _saying.is_empty():
		return 0.0
	return INF if _last_end_ms < 0 else (Time.get_ticks_msec() - _last_end_ms) / 1000.0


## Their line turned up or down as the camera moves (it carries on).
func set_db(speaker_key: String, db: float) -> void:
	var saying: Dictionary = _saying.get(speaker_key, {})
	if saying.get("player") != null and is_instance_valid(saying["player"]):
		(saying["player"] as AudioStreamPlayer).volume_db = db


## Silence this long, as the service sends it (the tests', with Hooks.fake_voice).
static func silence_bytes(seconds: float) -> PackedByteArray:
	var data := PackedByteArray()
	data.resize(int(seconds * RATE) * 2)
	return data


## A header's value from an HTTP answer's ("X-Sample-Rate: 24000"), or "".
static func header(headers: PackedStringArray, key: String) -> String:
	for line in headers:
		if line.to_lower().begins_with(key.to_lower() + ":"):
			return line.substr(key.length() + 1).strip_edges()
	return ""


func _ready() -> void:
	_bus()


func _exit_tree() -> void:
	for key in _saying.keys():
		_stop_speaker(key)
	_kill()


func _process(delta: float) -> void:
	for key in _saying.keys():
		_feed(key, delta)


## Feeds someone's line into their player as its sound comes in, as much as it has room for (with
## no sound made, as if played: the tests'); runs dry while it's being made: a pause, counted
## ("stalled"); done once it's all played.
func _feed(speaker_key: String, delta: float) -> void:
	var saying: Dictionary = _saying[speaker_key]
	var line: Dictionary = saying["line"]
	var rate := float(line["rate"])
	var bytes: PackedByteArray = line["bytes"]
	var room: int
	var playback: AudioStreamGeneratorPlayback = saying["playback"]
	if playback != null:
		room = playback.get_frames_available()
		saying["room"] = maxi(int(saying["room"]), room)  # (the most it's had: all its room, nothing queued)
		saying["ahead"] = (int(saying["room"]) - room) / rate
	else:
		saying["ahead"] = maxf(float(saying["ahead"]) - delta, 0.0)
		room = int((BUFFER - float(saying["ahead"])) * rate)
	@warning_ignore("integer_division")
	var unfed: int = bytes.size() / 2 - int(saying["fed"])
	var count := mini(room, unfed)
	if count > 0:
		if playback != null:
			var frames := PackedVector2Array()
			frames.resize(count)
			var at := int(saying["fed"]) * 2
			for k in count:
				var sample := bytes.decode_s16(at + k * 2) / 32768.0
				frames[k] = Vector2(sample, sample)
			playback.push_buffer(frames)
		saying["ahead"] = float(saying["ahead"]) + count / rate
		saying["fed"] = int(saying["fed"]) + count
		if bool(saying["dry"]):
			counts["stalled_ms"] = int(counts.get("stalled_ms", 0)) + Time.get_ticks_msec() - int(saying["dry_since"])
		saying["dry"] = false
	elif unfed == 0 and float(saying["ahead"]) <= DRY:
		if bool(line["done"]):
			counts["seconds"] = snappedf(float(counts.get("seconds", 0.0)) + bytes.size() / 2.0 / rate, 0.1)
			_stop_speaker(speaker_key)
			_last_end_ms = Time.get_ticks_msec()
		elif not bool(saying["dry"]):
			saying["dry"] = true
			saying["dry_since"] = Time.get_ticks_msec()
			counts["stalled"] = int(counts.get("stalled", 0)) + 1


func _stop_speaker(speaker_key: String) -> void:
	var saying: Dictionary = _saying.get(speaker_key, {})
	_saying.erase(speaker_key)
	if saying.is_empty():
		return
	if not bool(saying["line"]["done"]):
		saying["line"]["dropped"] = true  # (cut short: the rest isn't made)
	if saying["player"] != null and is_instance_valid(saying["player"]):
		(saying["player"] as AudioStreamPlayer).stop()
		(saying["player"] as AudioStreamPlayer).queue_free()


## Makes the lines waiting, one at a time, oldest first (one wanted soon first; a line dropped
## meanwhile is skipped), each one's sound read as it comes in.
func _make_next() -> void:
	if _making:
		return
	_making = true
	while not _queue.is_empty() and is_inside_tree() and state == "ready":
		var job: Array = _queue.pop_front()
		var line: Dictionary = _lines.get(str(job[0]), {})
		if line.is_empty():
			continue
		var since := Time.get_ticks_msec()
		var ok := await _stream(line, str(job[1]))
		if not is_inside_tree():
			return
		line["done"] = true
		if ok and line["bytes"].size() > 0:
			counts["made"] = int(counts.get("made", 0)) + 1
			counts["made_ms"] = int(counts.get("made_ms", 0)) + Time.get_ticks_msec() - since
			counts["first_ms"] = int(counts.get("first_ms", 0)) + int(line.get("first_ms", 0))
			_fails = 0
		elif not bool(line["dropped"]):
			_lines.erase(str(job[0]))
			counts["failed"] = int(counts.get("failed", 0)) + 1
			_fails += 1
			DebugLog.say("Voices", "MOSS couldn't say a line: it's babbled")
			if _fails >= FAILS_TO_GIVE_UP:
				_kill()
				_fail("%d lines failed in a row" % _fails)
	_making = false


## Asks the service for a line and reads its sound into line["bytes"] as it comes, until it's all
## come (true), or it fails, takes over SAY_SECONDS, or the line's dropped (hung up: its making
## stops). line["first_ms"]: how long its first sound took.
func _stream(line: Dictionary, body: String) -> bool:
	var http := HTTPClient.new()
	var since := Time.get_ticks_msec()
	var waiting := "MOSS (a line)"
	DebugLog.waiting(waiting)  # (what a freeze note says it was waiting on: watchdog.gd)
	var ok := false
	if http.connect_to_host("127.0.0.1", PORT) == OK:
		while http.get_status() in [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING] and Time.get_ticks_msec() - since < 2000:
			http.poll()
			await get_tree().process_frame
		if http.get_status() == HTTPClient.STATUS_CONNECTED \
				and http.request(HTTPClient.METHOD_POST, "/say", PackedStringArray(["Content-Type: application/json"]), body) == OK:
			while http.get_status() == HTTPClient.STATUS_REQUESTING and Time.get_ticks_msec() - since < SAY_SECONDS * 1000:
				http.poll()
				await get_tree().process_frame
			if http.has_response() and http.get_response_code() == 200:
				line["rate"] = maxi(int(header(http.get_response_headers(), "X-Sample-Rate")), 1)
				while http.get_status() == HTTPClient.STATUS_BODY and not bool(line["dropped"]) and is_inside_tree() \
						and Time.get_ticks_msec() - since < SAY_SECONDS * 1000:
					http.poll()
					var chunk := http.read_response_body_chunk()
					if chunk.is_empty():
						await get_tree().process_frame
						continue
					if not line.has("first_ms"):
						line["first_ms"] = Time.get_ticks_msec() - since
					var have: PackedByteArray = line["bytes"]
					have.append_array(chunk)
					line["bytes"] = have  # (a packed array's a copy: put back)
				ok = http.get_status() != HTTPClient.STATUS_BODY  # (all of it come)
	http.close()
	DebugLog.done(waiting)
	if line["bytes"].size() % 2 == 1:
		var whole: PackedByteArray = line["bytes"]
		whole.resize(whole.size() - 1)
		line["bytes"] = whole
	return ok and not bool(line["dropped"])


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
	var waiting := "MOSS (%s)" % path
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
	DebugLog.say("Voices", "stopped MOSS")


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
