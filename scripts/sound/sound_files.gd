extends RefCounted
## Every sound pre-rendered (29 Nov: making them all in code at each launch kept every core busy
## for about 40 seconds as the bar opened, the stutter at the start of a night): written once by
## tools/export_sounds.gd --game into sounds/<name>.wav (imported uncompressed, so each is the
## recipe's samples exactly), and read from there. A sound with no file yet is made in code as
## before, and noted (the night's stats count both). test_sound_files.gd checks every file is
## there and still matches its recipe: change a recipe, run the export again.

const DebugLog = preload("res://scripts/debug_log.gd")
const Hooks = preload("res://scripts/test_hooks.gd")

const FOLDER := "res://sounds/"
## The recipe scripts a file's made from (their MD5s go in RECIPES when they're exported, so a
## changed recipe is caught without remaking the long tunes in a test).
const RECIPE_SCRIPTS := ["res://scripts/sound/synth.gd", "res://scripts/sound/tunes.gd"]
const RECIPES := FOLDER + "recipes.json"

## Since the game started: "files" read in, "made" in code (no file), "ms" reading them, and
## "missing": the names made in code (NightStats.sound["files"]).
static var counts := {"files": 0, "made": 0, "ms": 0, "missing": []}


static func path_of(sound: String) -> String:
	return FOLDER + sound + ".wav"


static func has_file(sound: String) -> bool:
	return not Hooks.no_sound_files and ResourceLoader.exists(path_of(sound))


## The sound's file, looping if it's a loop (the WAV doesn't say), or null if it has none.
static func read(sound: String, loop: bool = false) -> AudioStreamWAV:
	if not has_file(sound):
		return null
	var began := Time.get_ticks_msec()
	var stream := load(path_of(sound)) as AudioStreamWAV
	if stream == null:
		return null
	if loop and stream.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = stream.data.size() >> 1
	counts["files"] = int(counts["files"]) + 1
	counts["ms"] = int(counts["ms"]) + Time.get_ticks_msec() - began
	return stream


## The sound from its file, or made by maker (no file yet: noted, once a sound).
static func read_or_make(sound: String, maker: Callable, loop: bool = false) -> AudioStreamWAV:
	var stream := read(sound, loop)
	if stream != null:
		return stream
	note_made(sound)
	return maker.call()


## A sound made in code for want of its file: counted, and noted once a sound.
static func note_made(sound: String) -> void:
	counts["made"] = int(counts["made"]) + 1
	if not (counts["missing"] as Array).has(sound):
		(counts["missing"] as Array).append(sound)
		DebugLog.say("Sound", "%s has no file (sounds/%s.wav): made in code (run tools/export_sounds.gd --game)" % [sound, sound])


## The recipe scripts' MD5s now: {path: md5} (of the text without carriage returns, so a
## Windows checkout and GitHub's Linux one agree).
static func recipe_sums() -> Dictionary:
	var sums := {}
	for script_path in RECIPE_SCRIPTS:
		sums[script_path] = FileAccess.get_file_as_string(script_path).replace("\r", "").md5_text()
	return sums


## The recipe scripts' MD5s when the files were written ({} if never).
static func exported_sums() -> Dictionary:
	if not FileAccess.file_exists(RECIPES):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(RECIPES))
	return parsed.get("recipes", {}) if parsed is Dictionary else {}

