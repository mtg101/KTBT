class_name Music
extends Node
## Background music: Arirang (the traditional Korean folk song, in the public domain), played
## now and then through the night on a gayageum-like plucked string over a soft drone, made
## in code like the other sounds (a placeholder until a real arrangement). It starts with the
## title screen and carries on from scene to scene (Game keeps it), playing, then leaving a
## quiet spell, so it isn't wall-to-wall music.
##
## A tune can come in over it (over(): songs as reactions, SoundCues.SONGS; the PD's picks
## later): the night's music fades down and waits, paused where it was (or its quiet spell
## held), the tune plays, and the night's music fades back up where it left off. One tune
## over it at a time: a new one cuts the last short. Each logged ("Music: ...") and counted
## (counts: the bar's screen hands it tonight's stats').

const Tunes = preload("res://scripts/sound/tunes.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const SoundFiles = preload("res://scripts/sound/sound_files.gd")

const BUS := "Music"
const RATE := 22050
const TEMPO := 66.0  # beats a minute, three to a bar
const DO := 392.0  # G4: "1" in the tune
const GAP := Vector2(20.0, 60.0)  # real seconds of quiet between plays
const FADE_SECONDS := 0.8  # the night's music down and a tune over it up (and back)
## How far up (dB) a tune the PD (or the crew) picks on the desk plays, over its own level: the
## night's music is meant to sit quietly under the tent, a pick to be heard (29 Nov: "very quiet").
const PICK_BOOST := 8.0
## How far up (dB) the music under "Previously on…" plays (Story.RECAP_STYLES' "music"): under
## the stings, but heard over the quiet of the full screen.
const RECAP_BOOST := 4.0

## Arirang in numbered notation: 1 2 3 5 6 are do re mi sol la, "l5" and "l6" the low sol
## and la; each note with its length in beats (3/4 time, four lines of four bars).
const ARIRANG := [
	["l5", 1.5], ["l6", 0.5], ["l5", 1.0], ["1", 1.5], ["2", 0.5], ["1", 1.0],
	["2", 1.0], ["3", 0.5], ["2", 0.5], ["1", 0.5], ["l6", 0.5], ["1", 1.5], ["l6", 0.5], ["l5", 1.0],
	["l5", 1.5], ["l6", 0.5], ["l5", 1.0], ["1", 1.5], ["2", 0.5], ["1", 0.5], ["2", 0.5],
	["3", 0.5], ["2", 0.5], ["1", 0.5], ["l6", 0.5], ["l5", 0.5], ["l6", 0.5], ["1", 3.0],
	["3", 1.5], ["3", 0.5], ["3", 1.0], ["3", 1.0], ["2", 1.0], ["1", 1.0],
	["2", 1.0], ["3", 0.5], ["2", 0.5], ["1", 0.5], ["l6", 0.5], ["1", 1.5], ["l6", 0.5], ["l5", 1.0],
	["l5", 1.5], ["l6", 0.5], ["l5", 1.0], ["1", 1.5], ["2", 0.5], ["1", 0.5], ["2", 0.5],
	["3", 0.5], ["2", 0.5], ["1", 0.5], ["l6", 0.5], ["l5", 0.5], ["l6", 0.5], ["1", 3.0],
]
const SEMITONES := {"l5": -5, "l6": -3, "1": 0, "2": 2, "3": 4, "5": 7, "6": 9}

static var _tune: AudioStreamWAV = null  # made once per run, on a worker thread
static var _task := -1

var volume := 0.5  # the Music slider, 0 to 1
var enabled := true  # the Music tick box
var _player: AudioStreamPlayer
var _wait := 0.0  # straight away the first time, as soon as it's made
## Tonight's tunes over the night (NightStats.sound["music"]): "over" tune -> how many times,
## "not_heard" (Music off, or no sound device, as in autoplay), "cut_short" (another came in
## over it), "unknown" (no such tune).
var counts: Dictionary = {}
var over_tune := ""  # the tune over the night's music now ("" for none)
var over_why := ""
var _over_boost := 0.0  # (the tune over it: how far up, a pick's PICK_BOOST)
var _over_left := 0.0  # real seconds until it hands back
var _mix := 0.0  # 0: the night's music; 1: the tune over it
var _over_player: AudioStreamPlayer
static var _made_tunes: Dictionary = {}  # each tune over the night, made once
## The tunes being made ahead on the worker thread (make_ahead): name -> {"task", "box"}, the
## box [the tune, ms it took] filled in by the worker and read once its task is done.
static var _making: Dictionary = {}


func _ready() -> void:
	volume = load_volume()
	enabled = load_enabled()
	if not Ambience.make_sound:
		return
	_bus()
	_apply_volume()
	_player = AudioStreamPlayer.new()
	_player.bus = BUS
	add_child(_player)
	_over_player = AudioStreamPlayer.new()
	_over_player.bus = BUS
	add_child(_over_player)
	if _tune == null and _task == -1:
		_tune = SoundFiles.read("arirang")  # (pre-rendered: sound/sound_files.gd)
		if _tune == null:
			_task = WorkerThreadPool.add_task(func(): _tune = make_tune())
	make_ahead(Tunes.TUNES.keys())  # (the PD's desk picks from them all: made now, never when first picked)


## The Music slider (0 is off), remembered for next time.
func set_volume(level: float) -> void:
	volume = clampf(level, 0.0, 1.0)
	_apply_volume()
	var settings := ConfigFile.new()
	settings.load(Ambience.settings_path)
	settings.set_value("music", "volume", volume)
	settings.save(Ambience.settings_path)


## The Music tick box: on or off (the volume's kept for when it's back on), remembered.
func set_enabled(on: bool) -> void:
	enabled = on
	_apply_volume()
	var settings := ConfigFile.new()
	settings.load(Ambience.settings_path)
	settings.set_value("music", "on", on)
	settings.save(Ambience.settings_path)


static func load_enabled() -> bool:
	var settings := ConfigFile.new()
	if settings.load(Ambience.settings_path) != OK:
		return true  # on by default
	return bool(settings.get_value("music", "on", true))


static func load_volume() -> float:
	var settings := ConfigFile.new()
	if settings.load(Ambience.settings_path) != OK:
		return 0.5
	return clampf(float(settings.get_value("music", "volume", 0.5)), 0.0, 1.0)


func _apply_volume() -> void:
	if not Ambience.make_sound:
		return
	AudioServer.set_bus_mute(_bus(), not enabled or volume <= 0.0)
	AudioServer.set_bus_volume_db(_bus(), linear_to_db(maxf(volume, 0.001)) - 12.0)


func _process(delta: float) -> void:
	if _task != -1 and _tune != null:  # (the tune's made: tidy its task up, once, whichever player sees it first)
		var task := _task
		_task = -1
		WorkerThreadPool.wait_for_task_completion(task)
	collect_ahead()
	_fade(delta)
	if over_tune != "" or _mix > 0.0:
		return  # (the quiet spell's held while a tune's over the night)
	if _player == null or _tune == null or _player.playing or _player.stream_paused:
		return
	_wait -= delta
	if _wait <= 0.0:
		_player.stream = _tune
		_player.pitch_scale = [1.0, 1.0, 0.944].pick_random()  # now and then a little lower and slower
		_player.play()
		_wait = randf_range(GAP.x, GAP.y)


## A tune over the night's music (Tunes.TUNES), handing back when it's done; why: what
## brought it in, for the log. False if there's no such tune, or it's already playing.
func over(tune_name: String, why: String = "", boost: float = 0.0) -> bool:
	var for_what := (" (%s)" % why) if why != "" else ""
	if not Tunes.TUNES.has(tune_name):
		DebugLog.say("Music", "no such tune: %s%s" % [tune_name, for_what])
		counts["unknown"] = int(counts.get("unknown", 0)) + 1
		return false
	if tune_name == over_tune:
		DebugLog.say("Music", "%s already playing%s" % [tune_name, for_what])
		return false
	var cutting := over_tune
	if cutting != "":
		counts["cut_short"] = int(counts.get("cut_short", 0)) + 1
	var made := tune_called(tune_name)
	var heard := Ambience.make_sound and _over_player != null and enabled and volume > 0.0
	var under := "over a quiet spell"
	if _player != null and (_player.playing or _player.stream_paused) and cutting == "":
		under = "Arirang paused at %.1fs" % _player.get_playback_position()
	elif cutting != "":
		under = "cutting %s short" % cutting
	var tally: Dictionary = counts.get("over", {})
	tally[tune_name] = int(tally.get(tune_name, 0)) + 1
	counts["over"] = tally
	var mood := str(Tunes.TUNES[tune_name]["mood"])
	var by_mood: Dictionary = counts.get("moods", {})
	by_mood[mood] = int(by_mood.get(mood, 0)) + 1
	counts["moods"] = by_mood
	if not heard:
		counts["not_heard"] = int(counts.get("not_heard", 0)) + 1
	over_tune = tune_name
	over_why = why
	_over_boost = boost
	_over_left = maxf(made.get_length() - FADE_SECONDS * 0.5, 0.5)
	DebugLog.say("Music", "%s over the night%s, %s, back in %.1fs, mood %s%s%s" % [tune_name, for_what, under, _over_left, mood, (", %.0fdB up (a pick)" % boost) if boost > 0.0 else "",
		"" if heard else " · not heard (%s)" % ("Music off" if not enabled or volume <= 0.0 else "no sound device")])
	if heard:
		_over_player.stream = made
		_over_player.volume_db = over_db(tune_name, _mix, boost)
		_over_player.play()
	return true


## A tune over the night's level (dB): its own (Tunes.TUNES), faded in by mix (0 to 1), and
## boost dB up (the PD's picks: PICK_BOOST, so a pick's heard over the tent; 29 Nov: "very quiet").
static func over_db(tune_name: String, mix: float, boost: float = 0.0) -> float:
	return float(Tunes.TUNES[tune_name]["level"]) + boost + linear_to_db(maxf(mix, 0.001))


## The night's music back now (before the tune's done); why for the log.
func back(why: String = "") -> void:
	if over_tune == "":
		return
	DebugLog.say("Music", "back to the night's music after %s%s" % [over_tune, (" (%s)" % why) if why != "" else ""])
	over_tune = ""
	over_why = ""
	_over_left = 0.0


## Where the mix is next frame: towards want (1: the tune over it; 0: the night's music) over
## FADE_SECONDS.
static func step_mix(mix: float, want: float, delta: float) -> float:
	return move_toward(mix, want, delta / FADE_SECONDS)


## The crossfade, each frame: the tune over the night counting down to handing back, and the
## two players' levels (the night's music paused while it's all the way down).
func _fade(delta: float) -> void:
	if over_tune != "":
		_over_left -= delta
		if _over_left <= 0.0:
			back("it's done")
	_mix = step_mix(_mix, 1.0 if over_tune != "" else 0.0, delta)
	if _player != null:
		_player.volume_db = linear_to_db(maxf(1.0 - _mix, 0.001))
		if _mix >= 1.0 and _player.playing:
			_player.stream_paused = true
		elif _mix < 1.0 and _player.stream_paused:
			_player.stream_paused = false
	if _over_player != null and _over_player.playing:
		if _mix <= 0.0 and over_tune == "":
			_over_player.stop()
		elif over_tune != "":
			_over_player.volume_db = over_db(over_tune, _mix, _over_boost)
		else:
			_over_player.volume_db = linear_to_db(maxf(_mix, 0.001)) - 6.0


## A night event (bar/night_events.gd): one with a song of its own (SoundCues.SONGS) brings
## its tune in over the night's music.
func event(kind: String, facts: Dictionary = {}, _about: Variant = null, _spot: Vector2 = Vector2.ZERO) -> void:
	var song := SoundCues.song_for(kind, facts)
	if not song.is_empty():
		over(str(song["tune"]), str(song.get("why", kind)))


## Tunes ready ahead, so the PD's desk never makes one on the spot (a long one froze the night
## for seconds): read from their pre-rendered files (sound/sound_files.gd), and only one with no
## file made in code, as its own task on the worker thread; the ones not ready yet and not
## already being made. Logged; collect_ahead picks the made ones up as they're done.
static func make_ahead(names: Array) -> void:
	var started := 0
	var read := 0
	var reading := Time.get_ticks_msec()
	for each in names:
		var tune_name := str(each)
		if _made_tunes.has(tune_name) or _making.has(tune_name) or not Tunes.TUNES.has(tune_name):
			continue
		var from_file := SoundFiles.read(tune_name)
		if from_file != null:
			_made_tunes[tune_name] = from_file
			read += 1
			continue
		SoundFiles.note_made(tune_name)
		var box := [null, 0]  # (the worker fills it in; read only once its task is done)
		var task := WorkerThreadPool.add_task(func():
			var began := Time.get_ticks_msec()
			box[0] = Tunes.make(tune_name)
			box[1] = Time.get_ticks_msec() - began)
		_making[tune_name] = {"task": task, "box": box}
		started += 1
	if read > 0:
		DebugLog.say("Tunes", "read %d from their files in %.2fs" % [read, (Time.get_ticks_msec() - reading) / 1000.0])
	if started > 0:
		DebugLog.say("Tunes", "making %d ahead on the worker thread (no file)" % started)


## The tunes made ahead that are done, moved in with the rest (each frame, and before one's
## asked for). Logged with how long each took.
static func collect_ahead() -> void:
	for tune_name in _making.keys():
		if WorkerThreadPool.is_task_completed(int(_making[tune_name]["task"])):
			_take_ahead(str(tune_name))


static func _take_ahead(tune_name: String) -> void:
	var making: Dictionary = _making[tune_name]
	_making.erase(tune_name)
	WorkerThreadPool.wait_for_task_completion(int(making["task"]))
	var made: AudioStreamWAV = making["box"][0]
	if made == null:
		DebugLog.say("Tunes", "%s couldn't be made ahead" % tune_name)
		return
	_made_tunes[tune_name] = made
	DebugLog.say("Tunes", "made %s (%.1fs long) ahead in %.2fs, on the worker thread%s" % [tune_name, made.get_length(), int(making["box"][1]) / 1000.0,
		" (the last of them)" if _making.is_empty() else ""])


## Whether a tune's ready to play without making it on the spot: made, or not being made ahead
## (then tune_called makes it, as in tests, with no sound).
static func is_ready(tune_name: String) -> bool:
	if _making.has(tune_name) and WorkerThreadPool.is_task_completed(int(_making[tune_name]["task"])):
		_take_ahead(tune_name)
	return not _making.has(tune_name)


## Whether a tune's being made ahead now (the desk's hover says so).
static func is_making(tune_name: String) -> bool:
	return _making.has(tune_name)


## A tune over the night, made once (the Sound test and tools/export_sounds.gd ask by name):
## one still being made ahead is waited for (logged), rather than made twice.
static func tune_called(tune_name: String) -> AudioStreamWAV:
	if _making.has(tune_name):
		var waited := Time.get_ticks_msec()
		_take_ahead(tune_name)
		DebugLog.say("Tunes", "waited %.2fs for %s (still being made ahead)" % [(Time.get_ticks_msec() - waited) / 1000.0, tune_name])
	if not _made_tunes.has(tune_name) and Tunes.TUNES.has(tune_name):
		var from_file := SoundFiles.read(tune_name)
		if from_file != null:
			_made_tunes[tune_name] = from_file
	if not _made_tunes.has(tune_name):
		var started := Time.get_ticks_msec()
		_made_tunes[tune_name] = Tunes.make(tune_name)
		if _made_tunes[tune_name] != null:
			DebugLog.say("Tunes", "made %s (%.1fs long) in %.2fs" % [tune_name, (_made_tunes[tune_name] as AudioStreamWAV).get_length(), (Time.get_ticks_msec() - started) / 1000.0])
	return _made_tunes[tune_name]


## The tune, made once (waiting for the worker thread if it's still being made): the Sound
## test and tools/export_sounds.gd ask for it by name (sound/sound_list.gd).
static func tune() -> AudioStreamWAV:
	if _tune == null and _task != -1:
		var task := _task
		_task = -1
		WorkerThreadPool.wait_for_task_completion(task)
	if _tune == null:
		_tune = SoundFiles.read("arirang")
	if _tune == null:
		_tune = make_tune()
	return _tune


## The tune as one sound: the melody twice, plucked, with a low string on each bar's first
## beat and a soft drone underneath (coming in on the second time through).
static func make_tune() -> AudioStreamWAV:
	var beat := 60.0 / TEMPO
	var beats := 0.0
	for note in ARIRANG:
		beats += float(note[1])
	var n := roundi((beats * 2.0 * beat + 4.0) * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var at := 0.0
	for _time_through in 2:
		var bar_beat := 0.0
		for note in ARIRANG:
			var f := DO * pow(2.0, float(SEMITONES[note[0]]) / 12.0)
			_pluck(out, roundi(at * beat * RATE), f, 0.5, 2.2)
			if is_zero_approx(fmod(bar_beat, 3.0)):  # the first beat of a bar
				_pluck(out, roundi(at * beat * RATE), DO / 4.0, 0.22, 2.6)
			at += float(note[1])
			bar_beat += float(note[1])
	var drone_from := roundi(beats * beat * RATE)
	for i in range(drone_from - RATE, n):  # the drone, fading in just before the second time
		var t := float(i) / RATE
		var level := clampf(float(i - drone_from + RATE) / (3.0 * RATE), 0.0, 1.0) * clampf(float(n - i) / (3.0 * RATE), 0.0, 1.0)
		var swell := 0.75 + 0.25 * sin(TAU * 0.15 * t)
		out[i] += (sin(TAU * DO / 4.0 * t) + 0.6 * sin(TAU * DO * 0.375 * t)) * 0.06 * level * swell
	var peak := 0.0001
	for v in out:
		peak = maxf(peak, absf(v))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, clampi(roundi(out[i] / peak * 0.8 * 32767.0), -32768, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	return stream


## A plucked string, a bit like a gayageum: a bright attack that mellows, and a slow vibrato
## that deepens as the note rings (the player pressing the string behind the bridge).
static func _pluck(out: PackedFloat32Array, start: int, f: float, amp: float, ring: float) -> void:
	var length := mini(roundi(ring * RATE), out.size() - start)
	var phase := 0.0
	# Each harmonic dies away at its own rate: multiplied down a little every sample.
	var d1 := exp(-2.2 / RATE)
	var d2 := exp(-4.0 / RATE)
	var d3 := exp(-7.0 / RATE)
	var e1 := amp
	var e2 := amp * 0.5
	var e3 := amp * 0.25
	var step := TAU * f / RATE
	for j in length:
		var bend := 1.0 + 0.006 * sin(TAU * 5.0 * j / RATE) * minf(1.0, j / (0.6 * RATE))
		phase += step * bend
		out[start + j] += (sin(phase) * e1 + sin(phase * 2.0) * e2 + sin(phase * 3.0) * e3) * minf(1.0, j / 40.0)
		e1 *= d1
		e2 *= d2
		e3 *= d3


static func _bus() -> int:
	var under := SoundCues.under_bus()  # (the tent's and the music's, so a sting can dip both)
	var index := AudioServer.get_bus_index(BUS)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, BUS)
		AudioServer.set_bus_send(index, AudioServer.get_bus_name(under))
		var room := AudioEffectReverb.new()  # a little room around it, as if from a radio across the street
		room.room_size = 0.5
		room.wet = 0.25
		AudioServer.add_bus_effect(index, room)
	return index
