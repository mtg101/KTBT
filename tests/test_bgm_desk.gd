extends GdUnitTestSuite
## Tests for scripts/bar/bgm_desk.gd, the PD's BGM 선곡 on the desk (and Music's tunes made
## ahead, the autopilot's picks, and the night stats' line): a button for every tune, by mood;
## a pick going over the night's music, the stop, logged and counted; the crew's desk; a tune
## made ahead on the worker thread, greyed out until it's ready, never made twice.

const BgmDesk = preload("res://scripts/bar/bgm_desk.gd")
const Hooks = preload("res://scripts/test_hooks.gd")
const Tunes = preload("res://scripts/sound/tunes.gd")
const Autopilot = preload("res://scripts/bar/autopilot.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

var _was_file
var _was_waiting: Array


func before_test() -> void:
	_was_file = DebugLog._file
	_was_waiting = DebugLog._waiting
	DebugLog._file = null  # (notes wait for a night's file: read them there)
	DebugLog._waiting = []


func after_test() -> void:
	DebugLog._file = _was_file
	DebugLog._waiting = _was_waiting


func _desk() -> BgmDesk:
	var was_sound := Ambience.make_sound
	Ambience.make_sound = false
	var music: Music = auto_free(Music.new())
	add_child(music)
	Ambience.make_sound = was_sound
	music.counts = {}
	var desk: BgmDesk = auto_free(BgmDesk.new())
	desk.setup(music)
	add_child(desk)
	return desk


func _notes(part: String) -> Array:
	return DebugLog._waiting.filter(func(line): return str(line).contains(part)).map(func(line): return str(line))


## Every tune has a button, grouped by mood in the moods' order, saying its mood (and its title
## where a mood has two), its hover the tune and what it's for; the heading's Hangul explained.
func test_a_button_for_every_tune_by_mood() -> void:
	var order := BgmDesk.order()
	assert_int(order.size()).is_equal(Tunes.TUNES.size())
	var moods := order.map(func(tune): return Tunes.moods().find(str(Tunes.TUNES[tune]["mood"])))
	for k in range(1, moods.size()):
		assert_bool(int(moods[k]) >= int(moods[k - 1])).override_failure_message("out of mood order: %s" % [order]).is_true()
	var desk := _desk()
	assert_int(desk.buttons.get_child_count()).is_equal(Tunes.TUNES.size() + 1)  # (and "■ night", first)
	assert_object(desk.buttons.get_child(0)).is_same(desk.stop_button)
	assert_int(desk.buttons.columns).is_equal(BgmDesk.COLUMNS)
	for button in desk.buttons.get_children():
		if button == desk.stop_button:
			continue
		var tune := str(button.name).trim_prefix("Bgm_")
		assert_str((button as Button).text).contains(str(Tunes.TUNES[tune]["mood"]))
		assert_bool((button as Button).disabled).is_false()
		assert_str((button as Button).tooltip_text.replace("\n", " ")).contains(str(Tunes.TUNES[tune]["title"]))
	assert_str(desk.heading.text).contains("seongok").contains("the night's music")
	assert_bool(desk.stop_button.disabled).is_true()


## A pick goes over the night's music (▶ on its button, the stop button showing); the crew's
## cuts it short; the stop hands back. Each logged, and counted by who, tune and mood.
func test_a_pick_goes_over_the_night_and_is_counted() -> void:
	var desk := _desk()
	assert_bool(desk.pick("saeya_saeya")).is_true()
	assert_str(desk.music.over_tune).is_equal("saeya_saeya")
	assert_str(desk.music.over_why).is_equal("the PD's pick")
	assert_str((desk.buttons.get_node("Bgm_saeya_saeya") as Button).text).is_equal("▶ sad")
	assert_bool(desk.stop_button.disabled).is_false()
	assert_bool(desk.pick("saeya_saeya")).is_false()  # (already playing)
	assert_bool(desk.pick("doraji", "crew")).is_true()
	assert_str(desk.music.over_tune).is_equal("doraji")
	desk.stop()
	assert_str(desk.music.over_tune).is_equal("")
	assert_bool(desk.stop_button.disabled).is_true()
	var picks: Dictionary = desk.music.counts["picks"]
	assert_dict(picks["by"]).is_equal({"pd": 1, "crew": 1})
	assert_dict(picks["moods"]).is_equal({"sad": 1, "warm": 1})
	assert_int(int(picks["stopped"])).is_equal(1)
	assert_int(int(desk.music.counts["over"]["saeya_saeya"])).is_equal(1)
	var lines := _notes("BGM 선곡")
	assert_int(lines.size()).override_failure_message("\n".join(PackedStringArray(lines))).is_equal(3)
	assert_str(lines[0]).contains("the PD picked saeya_saeya (sad)")
	assert_str(lines[1]).contains("the crew picked doraji (warm), over saeya_saeya")
	assert_str(lines[2]).contains("the PD stopped doraji early")
	assert_str("\n".join(PackedStringArray(_notes("  Music: ")))).contains("back to the night's music after doraji (the PD stopped it)")
	assert_str("\n".join(PackedStringArray(_notes("  Music: ")))).contains("%.0fdB up (a pick)" % Music.PICK_BOOST)  # (a pick's heard over the tent: 29 Nov)
	assert_float(Music.over_db("doraji", 1.0, Music.PICK_BOOST)).is_equal_approx(float(Tunes.TUNES["doraji"]["level"]) + Music.PICK_BOOST, 0.01)
	assert_str(NightStats.bgm_text(desk.music.counts)).is_equal("BGM picks: 2 (the PD's 1, the crew's 1) · sad 1, warm 1 · stopped early 1")


## While the crew run the desk, a player's click does nothing (the buttons greyed, the hover
## saying so); the crew's own picks go.
func test_the_crew_have_the_desk() -> void:
	var desk := _desk()
	desk.crew_running = true
	desk.refresh()
	assert_bool((desk.buttons.get_child(0) as Button).disabled).is_true()
	assert_str((desk.buttons.get_child(0) as Button).tooltip_text.replace("\n", " ")).contains("The crew are at the desk")
	assert_bool(desk.pick("canon")).is_false()
	assert_str(desk.music.over_tune).is_equal("")
	assert_bool(desk.pick("canon", "crew")).is_true()
	desk.stop()
	assert_str(desk.music.over_tune).is_equal("canon")  # (a player's stop does nothing either)
	desk.stop("crew")
	assert_str(desk.music.over_tune).is_equal("")


## A tune made ahead on the worker thread: its button greyed and a pick refused (counted) while
## it's being made, then ready, made once, logged; asked for while it's still being made, it's
## waited for rather than made twice.
func test_a_tune_made_ahead_is_ready_without_being_made_on_the_spot() -> void:
	var desk := _desk()
	Hooks.no_sound_files = true  # (as a tune with no file yet: sound/sound_files.gd)
	Music._made_tunes.erase("happy_birthday")
	Music.make_ahead(["happy_birthday", "no_such_tune"])
	assert_bool(Music.is_making("happy_birthday")).is_true()
	assert_bool(Music.is_making("no_such_tune")).is_false()
	var started := Time.get_ticks_msec()
	while not Music.is_ready("happy_birthday") and Time.get_ticks_msec() - started < 20000:  # (real time, not frames: a headless frame can be very quick, and 400 of them ran out under a full run's load, 5 Dec)
		await get_tree().process_frame
	assert_bool(Music.is_ready("happy_birthday")).is_true()
	var made := Music.tune_called("happy_birthday")
	assert_object(made).is_not_null()
	assert_object(Music.tune_called("happy_birthday")).is_same(made)
	var notes := "\n".join(PackedStringArray(_notes("  Tunes: ")))
	assert_str(notes).contains("making 1 ahead on the worker thread").contains("made happy_birthday (").contains("ahead in")
	Music._made_tunes.erase("happy_birthday")  # (again, asked for straight away: waited for)
	Music.make_ahead(["happy_birthday"])
	desk.refresh()
	if Music.is_making("happy_birthday"):  # (still going: greyed, a pick refused)
		assert_bool((desk.buttons.get_node("Bgm_happy_birthday") as Button).disabled).is_true()
		assert_bool(desk.pick("happy_birthday")).is_false()
		assert_int(int(desk.music.counts["picks"]["not_ready"])).is_equal(1)
	if Music.is_making("happy_birthday"):
		assert_object(Music.tune_called("happy_birthday")).is_not_null()
		assert_str("\n".join(PackedStringArray(_notes("  Tunes: ")))).contains("still being made ahead")
	Music.collect_ahead()
	while Music.is_making("happy_birthday"):
		await get_tree().process_frame
	assert_object(Music.tune_called("happy_birthday")).is_not_null()
	Hooks.no_sound_files = false
	Music._made_tunes.erase("happy_birthday")  # (with its file: read at once, never made)
	Music.make_ahead(["happy_birthday"])
	assert_bool(Music.is_making("happy_birthday")).is_false()
	assert_bool(Music.is_ready("happy_birthday")).is_true()
	assert_str("\n".join(PackedStringArray(_notes("  Tunes: ")))).contains("read 1 from their files")


## The autopilot PD: no pick before the first card's time or after 3am, none while a tune's
## playing, some through a night, every one a tune, counted.
func test_the_autopilot_picks_music_now_and_then() -> void:
	var pilot := Autopilot.new("bar-1 night 3")
	assert_str(pilot.music_due(18 * 60, false)).is_equal("")
	var picked := []
	var minutes := float(Autopilot.FIRST_CARD)
	while minutes < Autopilot.GIVE_UP_AT + 60:
		var tune := pilot.music_due(minutes, false)
		if tune != "":
			assert_bool(Tunes.TUNES.has(tune)).is_true()
			assert_bool(minutes < Autopilot.GIVE_UP_AT).is_true()
			picked.append(tune)
		minutes += 5.0
	assert_int(picked.size()).is_greater(0)
	assert_int(int(pilot.counts["music"])).is_equal(picked.size())
	var busy := Autopilot.new("bar-1 night 3")
	for k in 40:
		assert_str(busy.music_due(float(Autopilot.FIRST_CARD) + k * 50.0, true)).is_equal("")


## The night stats' line for it.
func test_the_night_stats_line() -> void:
	assert_str(NightStats.bgm_text({})).is_equal("BGM picks: none tonight")
	assert_str(NightStats.bgm_text({"picks": {"not_ready": 1}})).is_equal("BGM picks: none tonight · not ready yet 1")
	assert_str(NightStats.bgm_text({"picks": {"by": {"pd": 2}, "moods": {"sad": 1, "rush": 1}}})).is_equal("BGM picks: 2 (the PD's 2) · rush 1, sad 1")
	var stats := NightStats.new()
	stats.sound["music"] = {"picks": {"by": {"crew": 1}, "moods": {"warm": 1}}}
	stats.autopilot = {"cards": 1, "music": 1}
	assert_str(stats.panel_text(0, 0)).contains("BGM picks: 1 (the crew's 1) · warm 1").contains("BGM picks 1 ·")
