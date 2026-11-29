extends GdUnitTestSuite
## Tests for scripts/sound/sound_list.gd (every sound by group, with what it's for) and
## scripts/ui/sound_test.gd (Options → Sound test): nothing made goes unlisted, each says
## what it is and what plays it, and each sound played from the test is logged and counted.

const Tunes = preload("res://scripts/sound/tunes.gd")
const SoundList = preload("res://scripts/sound/sound_list.gd")
const SoundTest = preload("res://scripts/ui/sound_test.gd")
const KitSounds = preload("res://scripts/sound/kit_sounds.gd")
const OpeningSounds = preload("res://scripts/sound/opening_sounds.gd")
const CardSounds = preload("res://scripts/sound/card_sounds.gd")
const NightSounds = preload("res://scripts/sound/night_sounds.gd")
const Synth = preload("res://scripts/sound/synth.gd")
const DebugLog = preload("res://scripts/debug_log.gd")


## Every sound the game makes is in a group, once, with what it's for, and is made by its
## name alone; the hover says what plays it in a night (from the cue table).
func test_every_sound_is_listed_once_and_made_by_name() -> void:
	var made := ["arirang"]
	made.append_array(Tunes.TUNES.keys())  # (the tunes over the night: sound/tunes.gd)
	for table in [Ambience.LOOPS, Ambience.SOUNDS, Ambience.STINGS, KitSounds.SOUNDS, OpeningSounds.SOUNDS, CardSounds.SOUNDS, NightSounds.SOUNDS]:
		made.append_array(table.keys())
	var listed := SoundList.all()
	assert_array(listed).contains_exactly_in_any_order(made)
	for sound in listed:
		assert_int(listed.count(sound)).override_failure_message("%s is listed twice" % sound).is_equal(1)
		assert_str(str(SoundList.ABOUT.get(sound, ""))).override_failure_message("%s doesn't say what it's for" % sound).is_not_empty()
		if sound != "arirang":  # (two minutes long: made in the export and the Sound test)
			var samples := Synth.samples_of(SoundList.make(sound))
			assert_bool(samples.size() > 10 and Synth.peak(samples) > 0.1).override_failure_message("%s comes out silent" % sound).is_true()
	assert_str(SoundList.about("cash")).contains("night events: paid")
	assert_str(SoundList.about("dun")).contains("reactions:")
	assert_str(SoundList.about("rain")).contains("a loop")
	assert_bool(SoundList.expect("rain")["no_gaps"]).is_true()
	assert_float(SoundList.expect("kit_buzz")["pitch"][0][1]).is_equal(200.0)


## The Sound test: a row with a play button for every sound, by group, each with its hover;
## playing one logs it and says so (counted in tonight's stats by the bar); loops stop by
## themselves, and Stop stops it.
func test_the_sound_test_plays_each_and_logs_it() -> void:
	var was_file = DebugLog._file
	var was_waiting: Array = DebugLog._waiting
	DebugLog._file = null
	DebugLog._waiting = []
	var panel: SoundTest = auto_free(SoundTest.new())
	add_child(panel)
	var heard := []
	panel.played.connect(func(sound): heard.append(sound))
	for sound in SoundList.all():
		var button := panel.find_child("Play_" + sound, true, false) as Button
		assert_object(button).override_failure_message("no play button for %s" % sound).is_not_null()
		assert_str(button.tooltip_text).is_not_empty()
	(panel.find_child("Play_kit_buzz", true, false) as Button).pressed.emit()
	panel.play_sound("rain")
	(panel.find_child("StopSound", true, false) as Button).pressed.emit()
	var lines: Array = DebugLog._waiting.filter(func(line): return str(line).contains("Sound test: played")).map(func(line): return str(line))
	DebugLog._file = was_file
	DebugLog._waiting = was_waiting
	assert_array(heard).is_equal(["kit_buzz", "rain"])
	assert_int(lines.size()).is_equal(2)
	assert_str(lines[0]).contains("kit_buzz (The kit (try-outs)")
	assert_str((panel.find_child("NowPlaying", true, false) as Label).text).is_equal("Stopped.")
	(panel.find_child("CloseSoundTest", true, false) as Button).pressed.emit()
	assert_bool(panel.visible).is_false()
