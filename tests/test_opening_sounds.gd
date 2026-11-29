extends GdUnitTestSuite
## Tests for scripts/sound/opening_sounds.gd (sound step 1a): the tent going up in sound under
## the loading screen (a new bar's whole scene, a reopening's shorter one), the crew's
## captions' sounds, and the show's theme and bumper; each sound measuring as it should, and
## the opening logged and counted.

const OpeningSounds = preload("res://scripts/sound/opening_sounds.gd")
const SoundList = preload("res://scripts/sound/sound_list.gd")
const Synth = preload("res://scripts/sound/synth.gd")
const Hangul = preload("res://scripts/rules/hangul.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")


## A new bar: the tarp, the poles, the stools, the generator, the bulbs, the gas, the broth, the
## boil and the neon, in that order; reopening is shorter (unzipped, the lights, the pot on).
## Every one's a tent sound, listed in the Sound test.
func test_the_tent_goes_up_in_order() -> void:
	var order := []
	var last := -1.0
	for step in OpeningSounds.scene(false):
		assert_float(float(step[0])).is_greater(last)
		last = float(step[0])
		if not order.has(step[1]):
			order.append(step[1])
	assert_array(order).is_equal(["open_tarp", "open_poles", "open_stools", "open_generator", "open_bulb", "open_gas", "open_pour", "open_boil", "open_neon"])
	var again := OpeningSounds.scene(true).map(func(step): return str(step[1]))
	assert_str(str(again[0])).is_equal("open_unzip")
	assert_bool(again.has("open_tarp") or again.has("open_stools")).is_false()
	assert_float(OpeningSounds.scene_seconds(true)).is_less(OpeningSounds.scene_seconds(false))
	for step in OpeningSounds.scene(false) + OpeningSounds.scene(true):
		assert_bool(Ambience.is_tent_sound(str(step[1]))).is_true()
		assert_bool(SoundList.all().has(step[1])).is_true()
	assert_float(Ambience.tent_level("open_tarp")).is_equal(float(OpeningSounds.SOUNDS["open_tarp"]))


## Each is as long as it should be and at its pitch (the bulbs' and the neon's mains buzz at
## 120Hz, the theme's notes), and the theme's the same every night.
func test_each_measures_as_it_should() -> void:
	for sound in OpeningSounds.EXPECT:
		var x := OpeningSounds.make(sound)
		var span: Array = OpeningSounds.EXPECT[sound]["seconds"]
		assert_bool(Synth.length_of(x) >= float(span[0]) and Synth.length_of(x) <= float(span[1])).override_failure_message("%s is %.2fs long" % [sound, Synth.length_of(x)]).is_true()
		assert_bool(Synth.peak(x) > 0.05 and is_finite(Synth.peak(x))).override_failure_message("%s is silent or broken" % sound).is_true()
		for each in OpeningSounds.EXPECT[sound].get("pitch", []):
			var hz := Synth.pitch_of(x, float(each[0]))
			assert_float(hz).override_failure_message("%s at %.2fs: %.1fHz" % [sound, each[0], hz]).is_equal_approx(float(each[1]), float(each[1]) * 0.04)
	for sound in OpeningSounds.SOUNDS:
		assert_bool(OpeningSounds.EXPECT.has(sound)).override_failure_message("%s has no EXPECT" % sound).is_true()
	var theme := OpeningSounds.make("theme")
	for each in OpeningSounds.THEME_NOTES:
		assert_float(Synth.pitch_of(theme, float(each[0]), 200.0, 1500.0)).is_equal_approx(float(each[1]), float(each[1]) * 0.04)
	assert_float(Synth.pitch_of(OpeningSounds.make("bumper"), 0.2, 200.0, 1500.0)).is_equal_approx(392.0, 16.0)  # (its pickup's G)
	assert_array(theme).is_equal(OpeningSounds.make("theme"))
	assert_float(float(Ambience.STINGS["theme"])).is_less(0.0)
	assert_int(int(SoundCues.MIX["theme"]["rank"])).is_equal(0)  # (music: never cutting a sting off)


## The crew's captions have their sounds (a shutter, a meow, typing), each one a loading-screen
## caption, its Hangul explained; heard through the bar's sound, logged and counted with the
## opening, which stops when the loading screen goes.
func test_the_crew_captions_have_sounds() -> void:
	var english := LoadingScreen.LINES.map(func(line): return str(line[1]))
	for said in OpeningSounds.CAPTIONS:
		assert_bool(english.has(said)).override_failure_message("no loading caption \"%s\"" % said).is_true()
		assert_bool(Ambience.is_tent_sound(OpeningSounds.for_caption(said))).is_true()
	assert_str(OpeningSounds.for_caption("SOJU CHILLING…")).is_equal("")
	assert_str(str(Hangul.MEANINGS.get("자막팀 작업 중", ""))).contains("subtitle")
	var was_file = DebugLog._file
	var was_waiting: Array = DebugLog._waiting
	DebugLog._file = null
	DebugLog._waiting = []
	var ambience: Ambience = auto_free(Ambience.new())
	add_child(ambience)
	ambience.open_up(true)
	await await_millis(500)
	ambience.crew_caption("CAT AUDITIONS IN PROGRESS")
	ambience.crew_caption("SOJU CHILLING…")  # (no sound)
	ambience.stop_opening()
	await await_millis(1500)  # (stopped: no more of it)
	var lines: Array = DebugLog._waiting.filter(func(line): return str(line).contains("  Sound: ")).map(func(line): return str(line))
	DebugLog._file = was_file
	DebugLog._waiting = was_waiting
	var opening := ambience.opening
	assert_str(str(opening["scene"])).is_equal("reopening")
	assert_int(int(opening["played"])).is_equal(1)
	assert_int(int(opening["captions"])).is_equal(1)
	assert_bool(bool(opening["stopped"])).is_true()
	var log_text := "\n".join(PackedStringArray(lines))
	assert_str(log_text).contains("opening the bar in sound: reopening").contains("tent: open_unzip (opening the bar)")
	assert_str(log_text).contains("tent: meow (the loading screen's \"CAT AUDITIONS IN PROGRESS\")").contains("stopped after 1 sounds")
	assert_int(int(ambience.counts["played"]["open_unzip"])).is_equal(1)


## The opening in sound and the theme in the stats' THE STORY.
func test_the_opening_and_theme_are_counted() -> void:
	assert_str(NightStats.opening_sound_text({})).is_equal("")
	var said := NightStats.opening_sound_text({"opening_sounds": {"scene": "a new bar", "played": 12, "captions": 2, "stopped": false},
		"theme": ["theme (Previously on…'s title card)"]})
	assert_str(said).is_equal(" · in sound: a new bar, 12 sounds, crew captions 2 · theme: theme (Previously on…'s title card)")
	assert_str(NightStats.opening_sound_text({"opening_sounds": {"scene": "reopening", "played": 3, "captions": 0, "stopped": true}})).contains("3 sounds (cut short)")
	assert_str(NightStats.opening_sound_text({"recap_music": "canon (melodrama)"})).is_equal(" · music under the recap: canon (melodrama)")
	var stats := NightStats.new()
	stats.story = {"loading_seconds": 12.0, "opening_sounds": {"scene": "a new bar", "played": 12, "captions": 1, "stopped": false}}
	assert_str(stats.panel_text(0, 0)).contains("Opening: loading 12s").contains("in sound: a new bar, 12 sounds, crew captions 1")
