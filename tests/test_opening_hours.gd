extends GdUnitTestSuite
## Tests for a night's own opening hours (PLAN's Stage 3c, 1 Dec): their limits and autoplay's
## --hours (rules/night_rules.gd, autoplay.gd), what moves with closing (the last arrival, the
## cards, the autopilot, the regulars, the minute line), the prompts and the hover saying
## tonight's closing time, the stats, and the PD's hours in the edit suite. (A night on its own
## hours, and closing early against them, are in test_night.gd; old saves in test_save_upgrades.gd.)

const NightRules = preload("res://scripts/rules/night_rules.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const Autopilot = preload("res://scripts/bar/autopilot.gd")
const PdDesk = preload("res://scripts/bar/pd_desk.gd")
const Night = preload("res://scripts/bar/night.gd")
const Regulars = preload("res://scripts/rules/regulars.gd")
const MinuteLine = preload("res://scripts/bar/minute_line.gd")
const MinuteRatings = preload("res://scripts/rules/minute_ratings.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const Story = preload("res://scripts/rules/story.gd")
const Text = preload("res://scripts/rules/text.gd")
const EditSuite = preload("res://scripts/ui/edit_suite.gd")
const Hangul = preload("res://scripts/rules/hangul.gd")
const Autoplay = preload("res://scripts/autoplay.gd")

const LATE := {"open": 21 * 60, "close": 24 * 60}  # 9pm to midnight: autoplay's check
const OWNER := {"name": "Park Mi-sook", "hangul": "박미숙", "age": 61, "gender": "woman", "title": "Ajumma", "archetype": "gruff-but-soft ajumma", "appearance": "An apron.", "personality": "blunt", "speech_style": "blunt", "secret": "Once sang trot."}


func test_the_hours_limits() -> void:
	assert_str(NightRules.hours_problem(18 * 60, 27 * 60)).is_empty()  # (the usual)
	assert_str(NightRules.hours_problem(21 * 60, 24 * 60)).is_empty()  # (the shortest: 3 hours)
	assert_str(NightRules.hours_problem(17 * 60, 29 * 60)).is_empty()  # (the longest: 5pm to 5am)
	assert_str(NightRules.hours_problem(16 * 60, 27 * 60)).contains("opens between 5pm and 9pm")
	assert_str(NightRules.hours_problem(22 * 60, 27 * 60)).contains("not at 10pm")
	assert_str(NightRules.hours_problem(18 * 60, 23 * 60)).contains("closes between midnight and 5am")
	assert_str(NightRules.hours_problem(18 * 60, 30 * 60)).contains("not at 6am")
	assert_int(NightRules.EARLIEST_CLOSE - NightRules.LATEST_OPEN).is_greater_equal(NightRules.SHORTEST_NIGHT)  # (so the latest opening and the earliest closing, 9pm to midnight, are long enough)
	assert_dict(NightRules.bar_hours({})).is_equal({"open": 18 * 60, "close": 27 * 60})  # (a bar without any: 6pm to 3am)
	assert_dict(NightRules.bar_hours({"hours": LATE})).is_equal(LATE)
	assert_dict(NightRules.bar_hours({"hours": {"open": 12 * 60, "close": 27 * 60}})).is_equal(NightRules.usual_hours())  # (nonsense in a save: the usual)


func test_autoplays_hours_on_the_command_line() -> void:
	assert_dict(NightRules.parse_hours("21-24")).is_equal(LATE)
	assert_dict(NightRules.parse_hours("18-3")).is_equal({"open": 18 * 60, "close": 27 * 60})  # (0 to 5: the small hours)
	assert_dict(NightRules.parse_hours("18-27")).is_equal({"open": 18 * 60, "close": 27 * 60})
	assert_str(str(NightRules.parse_hours("9pm-midnight")["problem"])).contains("like 21-24")
	assert_str(str(NightRules.parse_hours("21-23")["problem"])).contains("--hours=21-23").contains("closes between")
	var batch = Autoplay.from_args(PackedStringArray(["--autoplay=2", "--hours=21-24"]))
	assert_dict(batch.hours).is_equal(LATE)
	assert_str(batch.summary_text("Test Pocha")).contains("Every night's hours: 9pm to midnight (--hours).")
	assert_dict(Autoplay.from_args(PackedStringArray(["--autoplay=2"])).hours).is_empty()  # (the bar's own)
	assert_object(Autoplay.from_args(PackedStringArray(["--autoplay=2", "--hours=20-22"]))).is_null()  # (a bad one: no batch)
	assert_str(Autoplay.hours_problem(PackedStringArray(["--autoplay=2", "--hours=20-22"]))).contains("closes between midnight and 5am")
	assert_str(Autoplay.hours_problem(PackedStringArray(["--autoplay=2", "--hours=21-24"]))).is_empty()


func test_the_hours_in_words() -> void:
	assert_str(NightRules.hour_text(21 * 60)).is_equal("9pm")
	assert_str(NightRules.hour_text(24 * 60)).is_equal("midnight")
	assert_str(NightRules.hour_text(27 * 60)).is_equal("3am")
	assert_str(NightRules.hour_text(24 * 60 + 30)).is_equal("12:30am")
	assert_str(NightRules.hours_text(LATE)).is_equal("9pm to midnight")
	assert_str(NightRules.hours_text(NightRules.usual_hours())).is_equal("6pm to 3am")


func test_arrivals_stay_on_the_clock_with_a_trickle_outside_the_table() -> void:
	assert_float(NightRules.arrivals_per_hour(22 * 60)).is_equal(4.8)  # (the rush, whatever the hours)
	assert_float(NightRules.arrivals_per_hour(17 * 60 + 30)).is_equal(NightRules.TRICKLE)  # (5pm)
	assert_float(NightRules.arrivals_per_hour(28 * 60)).is_equal(NightRules.TRICKLE)  # (4am)
	assert_int(NightRules.last_arrival(24 * 60)).is_equal(23 * 60 + 30)  # (nobody new in the last half hour)
	assert_int(NightRules.last_arrival(NightRules.CLOSE_MINUTES)).is_equal(NightRules.LAST_ARRIVAL_MINUTES)


func test_what_moves_with_closing() -> void:
	# The cards dealt: from an hour and a half after opening, none in the last hour and a half.
	assert_int(Plants.first_deal(18 * 60)).is_equal(Plants.FIRST_DEAL)
	assert_int(Plants.last_deal(27 * 60)).is_equal(Plants.LAST_DEAL)
	var desk := PdDesk.new(Night.new())
	desk.deal("bar night 1", {}, [], LATE)
	assert_float(desk.next_deal).is_equal(22.5 * 60)
	assert_float(desk.last_deal).is_equal(22.5 * 60)
	assert_array(desk.tick(22.5 * 60 + 1, {}).filter(func(d): return str(d["why"]) == "")).is_empty()  # (none after the last deal)
	# The autopilot: its cards from an hour after opening, all tried by closing, nothing after.
	var pilot := Autopilot.new("bar night 1")
	pilot.set_hours(LATE)
	pilot.plan(["phone", "rain", "cue_card", "ppl"], 21 * 60)
	for item in pilot.schedule:
		assert_float(float(item["at"])).is_between(22.0 * 60, 24.0 * 60 - 1)
	assert_str(pilot.music_due(24 * 60 + 5, false)).is_empty()
	assert_str(pilot.sfx_due(24 * 60 + 5)).is_empty()
	pilot.dealt("quiz", 23 * 60 + 50)
	assert_float(float(pilot.schedule[-1]["at"])).is_less(24.0 * 60)
	# The regulars: around their usual hour, within tonight's.
	assert_float(Regulars.arrival_time(19 * 60, 0.0, LATE)).is_equal(21.0 * 60 + 5)  # (a 7pm regular: just after opening)
	assert_float(Regulars.arrival_time(26 * 60, 1.0, LATE)).is_equal(23.0 * 60 + 25)  # (a late one: before the last arrival)
	assert_float(Regulars.arrival_time(22 * 60, 0.5, LATE)).is_equal(22.0 * 60)
	# The minute line: from opening to closing, and its card says so.
	var line := MinuteLine.new()
	line.open = 21.0 * 60
	line.close = 24.0 * 60
	line.tick(24.0 * 60 + 30, 2.0)
	assert_float(float(line.samples[0]["at"])).is_equal(21.0 * 60)
	assert_float(float(line.samples[-1]["at"])).is_equal(24.0 * 60)
	assert_str(str(MinuteRatings.card(2.0, {}, "phone", -1.0, -1, "9pm to midnight")["subtitle"])).is_equal("Tonight, 9pm to midnight")


func test_the_hover_and_the_prompts_say_tonights_closing_time() -> void:
	var hover := Text.card_text(NightRules.moment_card({"clock": 22 * 60 + 30, "open": 21 * 60, "close": 24 * 60, "hours_why": " (the crew's run; the bar's usual 6pm to 3am)"}))
	assert_str(hover).contains("Closing: 1h 30m to midnight").contains("Hours: 9pm to midnight tonight (the crew's run; the bar's usual 6pm to 3am)")
	assert_str(Text.card_text(NightRules.moment_card({"clock": 24 * 60 + 10, "close": 24 * 60}))).contains("past midnight")
	assert_str(Text.card_text(NightRules.moment_card({"clock": 22 * 60}))).contains("to 3am").contains("Hours: 6pm to 3am tonight")  # (the usual)
	var facts := Story.diary_facts([], {"owner": "Park Mi-sook", "closing": "midnight"})
	var diary := str(Prompts.diary_messages(OWNER, facts)[1]["content"])
	assert_str(diary).contains("It's midnight and the tarp's down.").not_contains("3am")
	facts["closed_early"] = "10:40pm"
	assert_str(str(Prompts.diary_messages(OWNER, facts)[1]["content"])).contains("at 10:40pm, before tonight's closing time of midnight")
	var closing := str(Prompts.closing_messages(OWNER, {"time": "10:40pm", "closing": "midnight"})[1]["content"])
	assert_str(closing).contains("Before tonight's closing time of midnight").not_contains("3am")
	assert_str(str(Prompts.closing_messages(OWNER, {"time": "11:40pm"})[1]["content"])).contains("closing time of 3am")  # (the usual)


func test_tonights_hours_in_the_stats() -> void:
	var stats := NightStats.new()
	assert_str(stats.hours_text()).is_empty()  # (before the night's opened)
	stats.story = {"date": "14 November", "hours": {"open": "9pm", "close": "midnight", "by": "run", "usual": false, "bar_usual": "6pm to 3am"}}
	assert_str(stats.hours_text()).is_equal("Hours: 9pm to midnight (the crew's run's; the bar's usual 6pm to 3am)")
	assert_str(stats.panel_text(0, 0)).contains("Hours: 9pm to midnight")
	stats.story["hours"] = {"open": "6pm", "close": "3am", "by": "bar", "usual": true, "bar_usual": "6pm to 3am"}
	assert_str(stats.hours_text()).is_equal("Hours: 6pm to 3am (the bar's usual)")


func test_the_pd_sets_tonights_hours_in_the_edit_suite() -> void:
	var cuts: Array = []
	var suite := EditSuite.new()
	add_child(suite)
	suite.open("season 1, episode 2", [{"hangul": "", "english": "A Night"}], "Will he?", [], [], {}, NightRules.usual_hours())
	suite.finished.connect(func(cut): cuts.append(cut))
	var heading := suite.find_child("HoursHeading", true, false) as Label
	assert_str(heading.tooltip_text).contains("영업시간 yeongeop sigan: opening hours")  # (its Korean, on hover)
	assert_int(suite.opens.get_selected_id()).is_equal(18 * 60)  # (the bar's usual, picked)
	assert_int(suite.closes.get_selected_id()).is_equal(27 * 60)
	assert_int(suite.opens.item_count).is_equal(5)  # (5pm to 9pm)
	assert_int(suite.closes.item_count).is_equal(6)  # (midnight to 5am)
	suite.pick_hours(21 * 60, 24 * 60)
	suite.cut()
	assert_dict(cuts[0].get("hours", {})).is_equal(LATE)


func test_the_usual_hours_are_no_change_and_an_open_night_has_none() -> void:
	var cuts: Array = []
	var suite := EditSuite.new()
	add_child(suite)
	suite.open("season 1, episode 2", [{"hangul": "", "english": "A Night"}], "Will he?", [], [], {}, LATE)
	suite.finished.connect(func(cut): cuts.append(cut))
	assert_int(suite.opens.get_selected_id()).is_equal(21 * 60)  # (this bar's usual, picked)
	suite.cut()
	assert_bool(cuts[0].has("hours")).is_false()  # (the bar's usual: nothing to change)
	var open_already := EditSuite.new()  # (the night's open: Close the bar ends it early, so no hours to set)
	add_child(open_already)
	open_already.open("season 1, episode 2", [{"hangul": "", "english": "A Night"}], "Will he?", [])
	assert_object(open_already.opens).is_null()
	assert_object(open_already.find_child("HoursHeading", true, false)).is_null()
	open_already.leave_it()


func test_the_hangul_is_explained() -> void:
	assert_str(str(Hangul.MEANINGS.get("영업시간", ""))).is_equal("yeongeop sigan: opening hours")
