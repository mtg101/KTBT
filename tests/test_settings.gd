extends GdUnitTestSuite
## Tests for scripts/settings.gd: the game's settings in one file, for everyone on this PC: the
## defaults on a first launch, each one remembered across a restart, and each change noted,
## counted and heard.

const Settings = preload("res://scripts/settings.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")

const TEST_SETTINGS := "user://test_settings_own.cfg"

var _heard: Array = []


func before_test() -> void:
	Settings.path = TEST_SETTINGS
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	Settings.counts = {}
	_heard = []


func after_test() -> void:
	Settings.unlisten(_hear)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS))
	Settings.path = "user://settings.cfg"
	Settings.counts = {}
	DebugLog.everything_to_console = false


func _hear(key: String, value: Variant) -> void:
	_heard.append([key, value])


func test_a_first_launch_has_the_defaults() -> void:
	assert_bool(FileAccess.file_exists(TEST_SETTINGS)).is_false()
	assert_bool(Settings.flag("screen/bubbles")).is_true()
	assert_bool(Settings.flag("screen/captions")).is_true()
	assert_bool(Settings.flag("screen/reading_pauses")).is_false()  # (off while we try the bar without them)
	assert_bool(Settings.flag("sound/on")).is_true()
	assert_float(Settings.level("sound/volume")).is_equal(0.8)
	assert_bool(Settings.flag("effects/on")).is_true()
	assert_float(Settings.level("effects/volume")).is_equal(0.8)
	assert_bool(Settings.flag("music/on")).is_true()
	assert_float(Settings.level("music/volume")).is_equal(0.5)
	assert_bool(Settings.flag("sound/background_quiet")).is_true()
	assert_float(float(Settings.read("voices/speed"))).is_equal(1.5)  # (the user's podcast speed, 4 Dec)
	assert_int(int(Settings.read("transcript/font_size", 15))).is_equal(15)  # (one with its own default)
	for key in Settings.DEFAULTS:
		assert_bool(Settings.NAMES.has(key)).override_failure_message("%s has no name" % key).is_true()
	assert_str(Settings.summary()).starts_with("Bubbles on · Captions on · Reading pauses off · Sound on · Sound volume 80%")


func test_each_setting_is_remembered_across_a_restart() -> void:
	var changed := {"screen/bubbles": false, "screen/captions": false, "screen/reading_pauses": true,
		"sound/on": false, "sound/volume": 0.3, "effects/on": false, "effects/volume": 0.4,
		"music/on": false, "music/volume": 0.0, "sound/background_quiet": false, "voices/on": false, "voices/volume": 0.2, "voices/speed": 2.0}
	assert_array(changed.keys()).contains_exactly_in_any_order(Settings.DEFAULTS.keys())  # (every one)
	for key in changed:
		Settings.change(key, changed[key])
	# A restart: nothing kept but the file.
	var file := ConfigFile.new()
	assert_int(file.load(TEST_SETTINGS)).is_equal(OK)
	for key in changed:
		assert_that(Settings.read(key)).override_failure_message(key).is_equal(changed[key])
	assert_bool(Ambience.load_enabled()).is_false()  # (the sound's own readers go through it)
	assert_float(Music.load_volume()).is_equal(0.0)
	Settings.save("transcript/font_size", 19)  # (the transcript's, kept with the rest)
	assert_int(int(Settings.read("transcript/font_size", 15))).is_equal(19)
	assert_bool(Settings.flag("screen/reading_pauses")).is_true()  # (and nothing else lost)


func test_a_change_is_noted_counted_and_heard() -> void:
	Settings.listen(_hear)
	DebugLog.everything_to_console = true
	DebugLog.printed = []
	Settings.change("screen/bubbles", false)
	Settings.change("sound/volume", 0.35, false)  # (a slider being dragged: kept and heard, not noted)
	Settings.change("sound/volume", 0.3, false)
	Settings.note("sound/volume", 0.3)  # (let go)
	Settings.change("voices/speed", 1.25)  # (a speed reads as one)
	assert_array(DebugLog.printed).contains_exactly(["Settings: Bubbles off", "Settings: Sound volume 30%", "Settings: Voice speed 1.25x"])
	assert_dict(Settings.counts).is_equal({"Bubbles": 1, "Sound volume": 1, "Voice speed": 1})
	assert_array(_heard).is_equal([["screen/bubbles", false], ["sound/volume", 0.35], ["sound/volume", 0.3], ["voices/speed", 1.25]])
	Settings.unlisten(_hear)
	Settings.change("screen/captions", false)
	assert_int(_heard.size()).is_equal(4)  # (no longer listening)
	assert_str(NightStats.settings_text(Settings.counts)).is_equal(" · options changed: Bubbles 1, Captions 1, Sound volume 1, Voice speed 1")
	assert_str(NightStats.settings_text({})).is_equal("")
