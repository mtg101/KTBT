extends GdUnitTestSuite
## Tests for the NG outtakes at 3am: the rules (scripts/rules/outtakes.gd: which turned-down lines
## are bloopers, why in a viewer's words, which few are shown), the screen (scripts/ui/ng_screen.gd)
## and the part (scripts/bar/outtakes.gd) on a made-up night, the cookie after it a made-up one
## (the real cookie's in test_replays.gd), and the night's stats keeping them as they're turned down.

const Outtakes = preload("res://scripts/rules/outtakes.gd")
const NgScreen = preload("res://scripts/ui/ng_screen.gd")
const OuttakesPart = preload("res://scripts/bar/outtakes.gd")
const Night = preload("res://scripts/bar/night.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")

const BRAND := "\"Soju Co\" is a real brand: make one up."
const DARK := "\"dead tired\" is too dark a turn of phrase for the bar."
const NUNA := "They've only just met: no oppa, hyung, nuna or eonni yet."
const MENU := "\"odeng_9\" isn't in the catalogue."

var _lines: Array = []
var _stings: Array = []
var _cookies := 0


func before_test() -> void:
	_lines = []
	_stings = []
	_cookies = 0


func _reply(line: String) -> String:
	return JSON.stringify({"line": line})


# --- The rules -----------------------------------------------------------------------------------

func test_a_turned_down_line_as_an_outtake() -> void:
	var take := Outtakes.take("line", BRAND, _reply("Another bottle of Soju Co!"), "Kim Ji-ho", 1300.0)
	assert_str(str(take["who"])).is_equal("Kim Ji-ho")
	assert_str(str(take["line"])).is_equal("Another bottle of Soju Co!")
	assert_str(str(take["why"])).is_equal("a real brand")
	assert_float(float(take["at"])).is_equal(1300.0)
	assert_str(str(Outtakes.take("chat_line", NUNA, _reply("Nuna, you're the best."), "Lee Min-ho", 1310.0)["why"])).is_equal("too familiar, too soon")


func test_not_every_turned_down_reply_is_a_blooper() -> void:
	assert_dict(Outtakes.take("line", MENU, _reply("One odeng, please."), "Kim Ji-ho", 0.0)).is_empty()  # (the code's business)
	assert_dict(Outtakes.take("order", BRAND, _reply("Soju Co"), "Kim Ji-ho", 0.0)).is_empty()  # (not someone's line)
	assert_dict(Outtakes.take("line", BRAND, _reply("Soju Co!"), "", 0.0)).is_empty()  # (nobody to say it)
	assert_dict(Outtakes.take("line", BRAND, "{not json", "Kim Ji-ho", 0.0)).is_empty()
	assert_dict(Outtakes.take("line", BRAND, _reply("  "), "Kim Ji-ho", 0.0)).is_empty()


func test_a_long_line_cut_at_a_word() -> void:
	var long := "word ".repeat(60).strip_edges()
	var cut := Outtakes.short(long)
	assert_int(cut.length()).is_less_equal(Outtakes.LINE_MOST)
	assert_str(cut).ends_with("word…")
	assert_str(Outtakes.short("Short.")).is_equal("Short.")


func test_three_shown_someone_new_for_something_new_first() -> void:
	var kept := [
		{"who": "A", "line": "1", "why": "x", "kind": "real brands", "at": 10.0},
		{"who": "A", "line": "2", "why": "x", "kind": "too dark", "at": 20.0},
		{"who": "B", "line": "3", "why": "x", "kind": "real brands", "at": 30.0},
		{"who": "C", "line": "4", "why": "x", "kind": "dark turns of phrase", "at": 40.0},
		{"who": "D", "line": "5", "why": "x", "kind": "sold out", "at": 50.0},
	]
	var picked := Outtakes.pick(kept)
	assert_int(picked.size()).is_equal(Outtakes.MOST)
	assert_array(picked.map(func(take): return take["line"])).is_equal(["1", "4", "5"])  # (in the night's order)
	assert_array(Outtakes.pick(kept.slice(0, 2)).map(func(take): return take["line"])).is_equal(["1", "2"])  # (fewer: whatever there is)
	assert_array(Outtakes.pick([])).is_empty()


func test_the_reels_korean_explained() -> void:
	assert_str(Glossary.hangul_tips(Outtakes.TITLE)).not_contains("Korean, in Hangul")


# --- The night's stats ---------------------------------------------------------------------------

func test_kept_as_theyre_turned_down() -> void:
	var stats := NightStats.new()
	stats.record_rejected("line", BRAND, _reply("Soju Co!"), "Kim Ji-ho", 1300.0)
	stats.record_rejected("line", MENU, _reply("odeng_9"), "Kim Ji-ho", 1301.0)  # (not one)
	assert_int((stats.outtakes["kept"] as Array).size()).is_equal(1)
	for k in Outtakes.KEEP + 3:
		stats.record_rejected("chat_line", DARK, _reply("I'm dead tired %d." % k), "Lee Min-ho", 1310.0 + k)
	assert_int((stats.outtakes["kept"] as Array).size()).is_equal(Outtakes.KEEP)
	assert_str(stats.outtakes_text()).is_equal("Outtakes: none at 3am (%d bloopers kept)" % Outtakes.KEEP)
	stats.outtakes["shown"] = 3
	assert_str(stats.outtakes_text()).is_equal("Outtakes: 3 shown at 3am of %d bloopers kept" % Outtakes.KEEP)


# --- The screen ----------------------------------------------------------------------------------

func test_the_screen_plays_each_outtake_then_ends() -> void:
	var screen := NgScreen.new()
	screen.time_scale = 0.01
	screen.sting = func(sound: String): _stings.append(sound)
	screen.setup([{"who": "Ji-ho", "line": "Soju Co!", "why": "a real brand", "when": "11:40pm"},
		{"who": "the owner", "line": "Dead tired.", "why": "too dark", "when": "12:05am"}])
	add_child(screen)
	assert_str((screen.title.get_child(0) as Label).text).is_equal(Outtakes.TITLE)
	assert_str(screen.heading.text).is_equal("JI-HO · 11:40PM")
	assert_str(screen.line.text).is_equal("«Soju Co!»")
	assert_str(screen.why.text).is_equal("cut: a real brand")
	var ended := []
	screen.finished.connect(func(skipped): ended.append(skipped))
	assert_bool(await _until(func(): return not ended.is_empty() or screen.shown == 1)).is_true()
	if ended.is_empty():
		assert_str(screen.heading.text).is_equal("THE OWNER · 12:05AM")
	assert_bool(await _until(func(): return not ended.is_empty())).is_true()
	assert_array(ended).is_equal([false])
	assert_int(_stings.count("screen_stamp")).is_equal(2)


func test_skip_ends_it() -> void:
	var screen := NgScreen.new()
	screen.setup([{"who": "Ji-ho", "line": "Soju Co!", "why": "a real brand", "when": "11:40pm"}])
	add_child(screen)
	var ended := []
	screen.finished.connect(func(skipped): ended.append(skipped))
	screen.skip.pressed.emit()
	assert_array(ended).is_equal([true])
	assert_bool(screen.skipped).is_true()


# --- The part ------------------------------------------------------------------------------------

func _part() -> OuttakesPart:
	var night := Night.new()
	night.owner = {"name": "Park Mi-sook"}
	var screens := Control.new()
	add_child(screens)
	auto_free(screens)
	var part := OuttakesPart.new()
	part.night = night
	part.screens = screens
	part.is_closed = func(): return false
	part.scaled = func(seconds: float) -> float: return seconds * 0.01
	part.sting = func(sound: String): _stings.append(sound)
	part.narrate = func(text: String): _lines.append(text)
	part.cookie = func() -> bool:
		_cookies += 1
		return true
	return part


func test_after_the_end_card_the_ng_reel_then_the_cookie() -> void:
	var part := _part()
	part.night.stats.record_rejected("line", BRAND, _reply("Soju Co!"), "Kim Ji-ho", 1300.0)
	part.night.stats.record_rejected("chat_line", DARK, _reply("Dead tired."), "Park Mi-sook", 1330.0)
	part.after_end_card()
	assert_object(part.screen).is_null()  # (the end card's time first)
	assert_bool(await _until(func(): return part.screen != null)).is_true()
	assert_str(part.screen.heading.text).is_equal("JI-HO · 9:40PM")
	assert_array(_stings).contains(["tv_trombone"])
	assert_str(str(_lines[0])).starts_with("NG 모음: tonight's outtakes.").contains("Ji-ho: «Soju Co!» (cut: a real brand).").contains("the owner: «Dead tired.»")
	assert_bool(await _until(func(): return _cookies == 1)).is_true()
	assert_int(int(part.night.stats.outtakes["shown"])).is_equal(2)
	assert_str(part.night.stats.outtakes_text()).is_equal("Outtakes: 2 shown at 3am of 2 bloopers kept")


func test_none_kept_none_shown_the_cookie_still() -> void:
	var part := _part()
	part.after_end_card()
	assert_bool(await _until(func(): return _cookies == 1)).is_true()
	assert_object(part.screen).is_null()
	assert_int(int(part.night.stats.outtakes["none"])).is_equal(1)
	assert_array(_lines).is_empty()


func test_the_bar_gone_nothing_more() -> void:
	var part := _part()
	part.night.stats.record_rejected("line", BRAND, _reply("Soju Co!"), "Kim Ji-ho", 1300.0)
	part.is_closed = func(): return true
	part.after_end_card()
	for _k in 30:
		await get_tree().process_frame
	assert_object(part.screen).is_null()
	assert_int(_cookies).is_equal(0)


func _until(condition: Callable) -> bool:
	for _k in 300:
		if condition.call():
			return true
		await get_tree().process_frame
	return false
