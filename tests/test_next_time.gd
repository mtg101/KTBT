extends GdUnitTestSuite
## Tests for scripts/rules/next_time.gd and ui/next_time_screen.gd, and the teaser's switch on
## ui/cut_choice.gd: the next-episode teaser at 3am (its clips from the cut, straight or bait,
## the narrator's line, what it does for tomorrow's rating, the payoff in "Previously on…", the
## viewers calling a bait out).

const NextTime = preload("res://scripts/rules/next_time.gd")
const NextTimeScreen = preload("res://scripts/ui/next_time_screen.gd")
const CutChoice = preload("res://scripts/ui/cut_choice.gd")
const PinCut = preload("res://scripts/rules/pin_cut.gd")
const Ratings = preload("res://scripts/rules/ratings.gd")
const Story = preload("res://scripts/rules/story.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Autopilot = preload("res://scripts/bar/autopilot.gd")

const SOO_AH := {"speaker": "Han Soo-ah", "text": "I bought it two years ago. I still carry it in my coat.", "at": 1300}
const JI_WOO := {"speaker": "Park Ji-woo", "text": "Same time tomorrow? Keep my corner seat.", "at": 1240}


func _moments() -> Array:
	return [{"kind": "big_moment", "who": "Han Soo-ah", "said": SOO_AH["text"], "mood": "sad", "size": 4, "at": 1300},
		{"kind": "big_moment", "who": "Park Ji-woo", "said": JI_WOO["text"], "mood": "warm", "size": 2, "at": 1240},
		{"kind": "big_moment", "who": "Choi Min-jun", "said": "", "mood": "funny", "size": 5, "at": 1350}]


func test_the_clips_come_from_the_cut_in_the_order_they_happened() -> void:
	var writers := NextTime.clips({"by": "writers"}, _moments())
	assert_int(writers.size()).is_equal(2)  # (a moment with nothing said has no clip)
	assert_str(str(writers[0]["speaker"])).is_equal("Park Ji-woo")  # (in time order, not by size)
	var pins := PinCut.judged([SOO_AH], [], [])
	var yours := NextTime.clips(PinCut.cut("pd", "click", pins), _moments())
	assert_int(yours.size()).is_equal(1)
	assert_str(str(yours[0]["text"])).is_equal(SOO_AH["text"])
	assert_array(NextTime.clips({"by": "writers"}, [])).is_empty()
	# (a writers' cut with too few moments said: topped up from the night's lines, none twice)
	var topped := NextTime.clips({"by": "writers"}, [_moments()[0]], [SOO_AH, {"speaker": "", "text": "Nobody."}, JI_WOO, {"speaker": "Kim Mi-sook", "text": "One more."}])
	assert_int(topped.size()).is_equal(NextTime.FEWEST)
	assert_str(str(topped[0]["speaker"])).is_equal("Park Ji-woo")


func test_bait_is_the_pds_switch_or_now_and_then_the_writers() -> void:
	assert_dict(NextTime.decide("bait", 0.99)).is_equal({"bait": true, "by": "pd"})
	assert_dict(NextTime.decide("straight", 0.0)).is_equal({"bait": false, "by": "pd"})
	assert_bool(bool(NextTime.decide("", 0.1)["bait"])).is_true()
	assert_bool(bool(NextTime.decide("", 0.5)["bait"])).is_false()
	assert_str(str(NextTime.decide("", 0.5)["by"])).is_equal("writers")


func test_a_bait_clip_is_cut_short_and_a_straight_one_whole() -> void:
	assert_str(NextTime.clip_words(SOO_AH["text"], false)).is_equal(SOO_AH["text"])
	var cut := NextTime.clip_words(SOO_AH["text"], true)
	assert_str(cut).is_equal("I bought it two years…")
	assert_str(NextTime.clip_words("Don't. Not here.", true)).is_equal("Don't. Not here.")  # (too short to cut)


func test_the_games_own_lines_name_the_clips_people() -> void:
	var made := [SOO_AH, JI_WOO]
	for roll in [0.0, 0.5, 0.99]:
		var bait := NextTime.stitched_line(made, true, "Haneul Pocha", roll)
		assert_bool(bait.contains("Soo-ah")).is_true()
		assert_bool(bait.contains("{")).is_false()
		assert_bool(NextTime.stitched_line(made, false, "Haneul Pocha", roll).contains("{")).is_false()
	assert_str(NextTime.stitched_payoff({"bait": true, "clips": made})).contains("oversold")
	assert_str(NextTime.stitched_payoff({"bait": false, "clips": made})).contains("As promised")


func test_the_ais_line_is_checked() -> void:
	var known := ["Han Soo-ah", "Park Ji-woo"]
	var fine := {"line": "  A ring kept for two years, and one person who tells her to stop…  "}
	assert_str(NextTime.validate_line(fine, known, Story.unknown_name)).is_empty()
	assert_str(str(fine["line"])).is_equal("A ring kept for two years, and one person who tells her to stop…")
	assert_str(NextTime.validate_line({"line": "x".repeat(200)}, known, Story.unknown_name)).contains("too long")
	assert_str(NextTime.validate_line({}, known, Story.unknown_name)).contains("line")
	assert_str(NextTime.validate_line({"line": "Soo-ah and Mi-rae, finally together tonight."}, known, Story.unknown_name)).contains("Mi-rae")


func test_the_prompt_says_whether_it_is_bait() -> void:
	var facts := {"bar": "Haneul Pocha", "bait": true, "clips": [{"speaker": "Han Soo-ah", "text": SOO_AH["text"], "shown": "I bought it two years…"}]}
	var asked := str(Prompts.next_time_messages(facts)[1]["content"])
	assert_str(asked).contains("bait")
	assert_str(asked).contains("the whole line")
	facts["bait"] = false
	assert_str(str(Prompts.next_time_messages(facts)[1]["content"])).contains("straight")


func test_tomorrows_rating_gets_a_little_for_straight_more_for_bait_less_for_baiting_again() -> void:
	assert_float(float(NextTime.points([])["points"])).is_equal(0.0)
	assert_float(float(NextTime.points([{"teaser": ""}])["points"])).is_equal(0.0)
	assert_float(float(NextTime.points([{"teaser": "straight"}])["points"])).is_equal(NextTime.STRAIGHT)
	assert_float(float(NextTime.points([{"teaser": "straight"}, {"teaser": "bait"}])["points"])).is_equal(NextTime.BAIT)
	assert_float(float(NextTime.points([{"teaser": "bait"}, {}, {}, {"teaser": "bait"}])["points"])).is_equal(NextTime.BAIT_AGAIN)
	assert_float(float(NextTime.points([{"teaser": "bait"}, {}, {}, {}, {"teaser": "bait"}])["points"])).is_equal(NextTime.BAIT)  # (four nights back: forgotten)
	var paid := NextTime.points([{"teaser": "bait"}, {"teaser": "bait"}])
	var night := {"peak_points": 0.5, "cards_taken_up": 3, "cut_points": 0.9, "recent": [9.5, 9.5]}  # (off the floor: Ratings.STEP_DOWN)
	var rated := Ratings.score([{"kind": "cliffhanger_answered", "at": 1200}], night.merged({"teaser_points": paid["points"], "teaser_words": paid["words"]}), 0.5)
	var plain := Ratings.score([{"kind": "cliffhanger_answered", "at": 1200}], night, 0.5)
	assert_float(float(rated["rating"])).is_less(float(plain["rating"]))
	assert_bool(rated["parts"].any(func(p): return str(p[0]).contains(NextTime.BAITED))).is_true()


func test_previously_on_pays_it_off_or_owns_up() -> void:
	var teaser := {"clips": [{"speaker": "Han Soo-ah", "text": SOO_AH["text"], "shown": "I bought it two years…", "at": 1300}], "line": "Was this goodbye?", "bait": true, "by": "pd"}
	var facts := {"episode": 6, "bar": "Haneul Pocha", "owner": "Kim Mi-sook", "names": ["Kim Mi-sook", "Han Soo-ah"],
		"last": {"moments": [{"who": "Han Soo-ah", "said": SOO_AH["text"], "mood": "sad"}], "next_time": teaser}}
	var asked := str(Prompts.recap_messages(facts)[1]["content"])
	assert_str(asked).contains("bait teaser")
	assert_str(asked).contains("\"payoff\"")
	var stitched := Story.stitched_recap(facts)
	assert_str(str(stitched["payoff"])).contains("oversold")
	var reply := {"beats": ["Soo-ah carries a ring.", "Nobody asks why."], "teaser": "Will she give it", "payoff": "We may have oversold that: she meant the ring box was empty."}
	assert_str(Story.validate_recap(reply, facts)).is_empty()
	assert_str(str(reply["payoff_by"])).is_equal("ai")
	var none := {"beats": ["Soo-ah carries a ring.", "Nobody asks why."], "teaser": "Will she give it"}
	assert_str(Story.validate_recap(none, facts)).is_empty()  # (no payoff: the game's own goes in, the recap stands)
	assert_str(str(none["payoff_by"])).is_equal("game")
	facts["last"].erase("next_time")
	assert_str(str(Prompts.recap_messages(facts)[1]["content"])).not_contains("payoff")


func test_the_viewers_call_a_bait_out_and_the_hangul_is_explained() -> void:
	for roll in [0.0, 0.5, 0.99]:
		assert_str(NextTime.bait_comment(roll)).contains(NextTime.BAITED)
	for word in [NextTime.WORD, NextTime.BAIT_WORD, NextTime.OWN_UP, NextTime.AS_PROMISED, NextTime.BAITED, "낚시 예고"]:
		assert_str(Glossary.hangul_tip(word)).is_not_empty()


func test_the_autopilot_flips_the_switch_now_and_then() -> void:
	var crew := Autopilot.new("teaser test")
	var flips: Array = []
	for k in 200:
		flips.append(crew.teaser_switch())
	var baits := flips.count("bait")
	assert_int(baits).is_between(15, 70)
	assert_int(flips.count("straight")).is_equal(200 - baits)
	assert_str(str(crew.counts["teaser"])).is_not_empty()


func test_the_cut_screens_switch_is_read_once_a_cut_is_picked() -> void:
	var choice: CutChoice = auto_free(CutChoice.new())
	add_child(choice)
	choice.open(PinCut.judged([SOO_AH], [], []), [], "S1 · EP 5", 60.0)
	assert_str(choice.teaser_switch).is_empty()
	assert_object(choice.find_child("TeaserSwitch", true, false)).is_not_null()
	choice.bait_button.pressed.emit()
	assert_str(choice.teaser_switch).is_equal("bait")
	assert_bool(choice.stepped_in).is_true()  # (the switch stops the clock)
	assert_str((choice.find_child("TeaserLeft", true, false) as Label).text).contains("owns up")
	choice.choose("pd", "click")
	choice.straight_button.pressed.emit()  # (too late: the cut's gone out)
	assert_str(choice.teaser_switch).is_equal("bait")


func test_the_screen_opens_on_its_title_plays_the_clips_one_at_a_time_and_goes_on_by_itself() -> void:
	var screen: NextTimeScreen = auto_free(NextTimeScreen.new())
	screen.time_scale = 0.02
	add_child(screen)
	var shown := [{"speaker": "Park Ji-woo", "shown": "Same time tomorrow?", "at": 1240, "face": null}, {"speaker": "Han Soo-ah", "shown": "I bought it two years…", "at": 1300, "face": null}]
	var ended := [false]
	screen.finished.connect(func(): ended[0] = true)
	screen.play(shown, "S1 · EP 5", "Haneul Pocha", true, "The game's own line.")
	assert_bool(screen.title_card.visible).is_true()
	assert_str((screen.find_child("NextTimeTitle", true, false) as Label).text).is_equal(NextTime.WORD)
	assert_object(screen.bait_tag).is_not_null()
	assert_bool(await _until(func(): return screen.clip_now == 0)).is_true()
	assert_bool(screen.title_card.visible).is_false()
	assert_str(screen.said_text()).contains("Same time tomorrow?")
	screen.set_line("A ring kept for two years…")
	assert_bool(await _until(func(): return screen.at_end)).is_true()
	assert_int(screen.clip_now).is_equal(1)  # (both clips played)
	assert_str(screen.line_label.text).is_equal("A ring kept for two years…")
	assert_str(screen.line_by).is_equal("ai")
	assert_bool(await _until(func(): return ended[0])).is_true()  # (no click needed, as "Previously on…")
	assert_array(screen.stings).is_equal(["dun", "whoosh", "whoosh", "pop"])  # (each thing comes on with a hit)


func test_skip_ends_it_and_the_games_line_goes_in() -> void:
	var screen: NextTimeScreen = auto_free(NextTimeScreen.new())
	add_child(screen)
	var ended := [false]
	screen.finished.connect(func(): ended[0] = true)
	screen.play([{"speaker": "Han Soo-ah", "shown": "Hi.", "at": 1300, "face": null}], "S1 · EP 5", "Haneul Pocha", false, "The game's own line.")
	assert_object(screen.bait_tag).is_null()
	assert_str(screen.button.text).contains("Skip")
	screen.button.pressed.emit()
	assert_bool(screen.skipped).is_true()
	assert_bool(ended[0]).is_true()
	assert_str(screen.line).is_equal("The game's own line.")
	assert_str(screen.line_by).is_equal("game")


func _until(check: Callable) -> bool:
	for k in 100:
		if check.call():
			return true
		await await_millis(20)
	return bool(check.call())
