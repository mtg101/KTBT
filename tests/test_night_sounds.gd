extends GdUnitTestSuite
## Tests for scripts/sound/night_sounds.gd and the background remade (sound step 2): the busier
## night's one-offs, each measuring as it should and played by something (a night event, or the
## tent's own: the umbrella in the wet, the tarp in the wind, the passers-by, closing up); the
## rain's runoff and snow's hush in the mix; each logged and counted.

const NightSounds = preload("res://scripts/sound/night_sounds.gd")
const SoundList = preload("res://scripts/sound/sound_list.gd")
const Synth = preload("res://scripts/sound/synth.gd")


## Each is as long as it should be, heard and not broken, in the Sound test, on the Sound slider.
func test_each_measures_as_it_should() -> void:
	for sound in NightSounds.EXPECT:
		var x := NightSounds.make(sound)
		var span: Array = NightSounds.EXPECT[sound]["seconds"]
		assert_bool(Synth.length_of(x) >= float(span[0]) - 0.6 and Synth.length_of(x) <= float(span[1])).override_failure_message("%s is %.2fs long" % [sound, Synth.length_of(x)]).is_true()
		assert_bool(Synth.peak(x) > 0.02 and is_finite(Synth.peak(x))).override_failure_message("%s is silent or broken" % sound).is_true()
		assert_bool(SoundList.all().has(sound)).is_true()
		assert_bool(Ambience.is_tent_sound(sound)).is_true()
	for sound in NightSounds.SOUNDS:
		assert_bool(NightSounds.EXPECT.has(sound)).override_failure_message("%s has no EXPECT" % sound).is_true()
	assert_array(NightSounds.make("steps")).is_equal(NightSounds.make("steps"))


## The rain runs off the tarp's edge (a little in drizzle); snow has its hush.
func test_the_weather_mix() -> void:
	assert_float(Ambience.mix({"weather": "rain"})["runoff"]).is_equal(1.0)
	assert_float(Ambience.mix({"weather": "drizzle"})["runoff"]).is_greater(0.0)
	assert_float(Ambience.mix({"weather": "clear"})["runoff"]).is_equal(0.0)
	assert_float(Ambience.mix({"weather": "snow"})["hush"]).is_equal(1.0)
	assert_float(Ambience.mix({"weather": "rain"})["hush"]).is_equal(0.0)


## Someone walking up in the rain: their footsteps and the umbrella shaken off (in the dry, just
## the steps); closing up: the stools and the tarp; the cat fed: a purr. Each logged and counted.
func test_the_busier_night_is_heard() -> void:
	var ambience: Ambience = auto_free(Ambience.new())
	add_child(ambience)
	ambience.set_scene({"weather": "rain", "people": 1, "open": true})
	ambience.event("arrived", {"name": "Ji-yoon"})
	ambience.set_scene({"weather": "clear", "people": 1, "open": true})
	ambience.event("arrived", {"name": "Min-ho"})
	ambience.event("cat_fed", {})
	ambience.close_up()
	var played: Dictionary = ambience.counts["played"]
	assert_int(int(played["steps"])).is_equal(2)
	assert_int(int(played["umbrella"])).is_equal(1)
	assert_int(int(played["purr"])).is_equal(1)
	assert_int(int(played["stools_stacked"])).is_equal(1)
	assert_int(int(played["tarp_down"])).is_equal(1)
	assert_int(int(ambience.counts["closed_up"])).is_equal(1)
	for sound in ["steps", "umbrella", "chopsticks", "ladle", "pan", "purr", "chirp", "stools_stacked", "tarp_down", "tarp_flap", "passersby"]:
		assert_bool(SoundList.about(sound) != "").is_true()
	for sound in ["steps", "chopsticks", "ladle", "pan", "purr", "chirp"]:
		assert_bool(SoundList.used_by(sound).size() > 0).override_failure_message("%s isn't played by any night event" % sound).is_true()
