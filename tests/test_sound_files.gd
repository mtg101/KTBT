extends GdUnitTestSuite
## Tests for scripts/sound/sound_files.gd (every sound pre-rendered into sounds/ by
## tools/export_sounds.gd --game, and read from there): every sound has its file, each still
## its recipe's (or its recipe scripts unchanged since the export: the tunes take too long to
## remake here), a loop's file loops, one with no file is made in code and noted, the stats.

const SoundFiles = preload("res://scripts/sound/sound_files.gd")
const SoundList = preload("res://scripts/sound/sound_list.gd")
const Tunes = preload("res://scripts/sound/tunes.gd")
const Synth = preload("res://scripts/sound/synth.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")

const RE_EXPORT := " (run tools/export_sounds.gd --game, then import in Godot)"


## Every sound in the list has its file, uncompressed (the import keeps the recipe's samples).
func test_every_sound_has_its_file() -> void:
	for sound in SoundList.all():
		assert_bool(SoundFiles.has_file(sound)).override_failure_message("%s has no file%s" % [sound, RE_EXPORT]).is_true()
		var stream := SoundFiles.read(sound)
		assert_int(stream.format).override_failure_message("%s isn't 16-bit PCM (its .import's compress/mode should be 0)" % sound).is_equal(AudioStreamWAV.FORMAT_16_BITS)
		assert_int(stream.mix_rate).is_equal(Synth.RATE)


## Each file is its recipe's sound: the short ones and Arirang remade and compared (a sample
## or two may round differently on another machine, so a hair's difference passes), the
## tunes by their recipe scripts' MD5s at the export.
func test_the_files_are_still_their_recipes() -> void:
	for sound in SoundList.all():
		if Tunes.TUNES.has(sound):
			continue
		var file := SoundFiles.read(sound).data
		var fresh := SoundList.make_fresh(sound).data
		if file == fresh:
			continue
		assert_int(file.size()).override_failure_message("%s's file isn't its recipe's length any more%s" % [sound, RE_EXPORT]).is_equal(fresh.size())
		var worst := 0
		for i in range(0, fresh.size(), 2):
			worst = maxi(worst, absi(file.decode_s16(i) - fresh.decode_s16(i)))
		assert_int(worst).override_failure_message("%s's file isn't its recipe's sound any more%s" % [sound, RE_EXPORT]).is_less_equal(2)
	var exported := SoundFiles.exported_sums()
	var now := SoundFiles.recipe_sums()
	for script_path in now:
		assert_str(str(exported.get(script_path, ""))).override_failure_message("%s changed since the tunes were exported%s" % [script_path, RE_EXPORT]).is_equal(str(now[script_path]))


## A loop's file loops end to end (the WAV doesn't say), and the ambience plays the file.
func test_a_loop_s_file_loops() -> void:
	var rain := SoundFiles.read("rain", true)
	assert_int(rain.loop_mode).is_equal(AudioStreamWAV.LOOP_FORWARD)
	assert_int(rain.loop_end).is_equal(rain.data.size() >> 1)
	var files := int(SoundFiles.counts["files"])
	var made := Ambience.made("rain")
	assert_int(made.loop_mode).is_equal(AudioStreamWAV.LOOP_FORWARD)
	assert_int(int(SoundFiles.counts["files"])).is_equal(files + 1)
	assert_int(SoundFiles.read("dun").loop_mode).is_equal(AudioStreamWAV.LOOP_DISABLED)


## A sound with no file is made in code, counted and noted once; the stats line says so.
func test_a_sound_with_no_file_is_made_and_noted() -> void:
	var was: Dictionary = SoundFiles.counts.duplicate(true)
	var stream := SoundFiles.read_or_make("no_such_sound", func(): return Ambience.make("click"))
	assert_object(stream).is_not_null()
	assert_bool((SoundFiles.counts["missing"] as Array).has("no_such_sound")).is_true()
	assert_int(int(SoundFiles.counts["made"])).is_equal(int(was["made"]) + 1)
	assert_str(NightStats.sound_files_text({"files": 120, "ms": 400, "made": 1, "missing": ["no_such_sound"]})).is_equal(" · sounds from files 120 (0.4s), made in code 1 (no_such_sound)")
	assert_str(NightStats.sound_files_text({})).is_empty()
	var stats := NightStats.new()
	stats.sound["files"] = {"files": 168, "ms": 900, "made": 0, "missing": []}
	assert_str(stats.sound_text()).contains("sounds from files 168 (0.9s), made in code 0")
	SoundFiles.counts = was
