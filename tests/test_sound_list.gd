extends GdUnitTestSuite
## Tests for scripts/sound/sound_list.gd (every sound by group, with what it's for, for the
## export and its checks): nothing made goes unlisted, and each says what it is and what plays it.

const Tunes = preload("res://scripts/sound/tunes.gd")
const SoundList = preload("res://scripts/sound/sound_list.gd")
const KitSounds = preload("res://scripts/sound/kit_sounds.gd")
const OpeningSounds = preload("res://scripts/sound/opening_sounds.gd")
const CardSounds = preload("res://scripts/sound/card_sounds.gd")
const NightSounds = preload("res://scripts/sound/night_sounds.gd")
const VoiceSounds = preload("res://scripts/sound/voice_sounds.gd")
const Synth = preload("res://scripts/sound/synth.gd")
const DebugLog = preload("res://scripts/debug_log.gd")


## Every sound the game makes is in a group, once, with what it's for, and is made by its
## name alone; the hover says what plays it in a night (from the cue table).
func test_every_sound_is_listed_once_and_made_by_name() -> void:
	var made := ["arirang"]
	made.append_array(Tunes.TUNES.keys())  # (the tunes over the night: sound/tunes.gd)
	for table in [Ambience.LOOPS, Ambience.SOUNDS, Ambience.STINGS, KitSounds.SOUNDS, OpeningSounds.SOUNDS, CardSounds.SOUNDS, NightSounds.SOUNDS, VoiceSounds.SOUNDS]:
		made.append_array(table.keys())
	var listed := SoundList.all()
	assert_array(listed).contains_exactly_in_any_order(made)
	for sound in listed:
		assert_int(listed.count(sound)).override_failure_message("%s is listed twice" % sound).is_equal(1)
		assert_str(str(SoundList.ABOUT.get(sound, ""))).override_failure_message("%s doesn't say what it's for" % sound).is_not_empty()
		if sound != "arirang":  # (two minutes long: made in the export)
			var samples := Synth.samples_of(SoundList.make(sound))
			assert_bool(samples.size() > 10 and Synth.peak(samples) > 0.1).override_failure_message("%s comes out silent" % sound).is_true()
	assert_str(SoundList.about("cash")).contains("night events: paid")
	assert_str(SoundList.about("dun")).contains("reactions:")
	assert_str(SoundList.about("rain")).contains("a loop")
	assert_bool(SoundList.expect("rain")["no_gaps"]).is_true()
	assert_float(SoundList.expect("kit_buzz")["pitch"][0][1]).is_equal(200.0)
