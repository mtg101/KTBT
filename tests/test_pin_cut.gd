extends GdUnitTestSuite
## Tests for scripts/rules/pin_cut.gd, ui/cut_choice.gd and ui/clips_row.gd: the PD's pins paying
## off on the night (a pin worth keeping or ordinary, its bump on the minute line, the 3am choice
## of the writers' cut or theirs, the clips and the viewers' comment on the best), and tomorrow's
## "Previously on…" built on the pins only when the PD's cut went out.

const PinCut = preload("res://scripts/rules/pin_cut.gd")
const MinuteRatings = preload("res://scripts/rules/minute_ratings.gd")
const Ratings = preload("res://scripts/rules/ratings.gd")
const Story = preload("res://scripts/rules/story.gd")
const Viewers = preload("res://scripts/rules/viewers.gd")
const Prompts = preload("res://scripts/ai/prompts.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const CutChoice = preload("res://scripts/ui/cut_choice.gd")
const ClipsRow = preload("res://scripts/ui/clips_row.gd")

const SOO_AH := {"speaker": "Han Soo-ah", "text": "I bought it two years ago. I still carry it.", "at": 1300}
const JI_WOO := {"speaker": "Park Ji-woo", "text": "Same time tomorrow? Keep my corner seat.", "at": 1400}
const RIDER := {"speaker": "Choi Min-jun", "text": "Is it always this spicy?", "at": 1450}


func _moments() -> Array:
	return [{"kind": "big_moment", "who": "Han Soo-ah", "said": SOO_AH["text"], "mood": "sad", "size": 4}]


func _cards() -> Array:
	return [{"who": "Park Ji-woo", "text": JI_WOO["text"]}]


func _judged() -> Array:
	return PinCut.judged([SOO_AH, JI_WOO, RIDER], _moments(), _cards())


func test_a_pin_is_worth_keeping_for_a_moment_a_card_or_the_camera() -> void:
	assert_str(PinCut.why(SOO_AH, _moments(), _cards())).is_equal("moment")
	assert_str(PinCut.why(JI_WOO, _moments(), _cards())).is_equal("card")
	assert_str(PinCut.why(RIDER, _moments(), _cards())).is_equal("ordinary")
	var on_camera := RIDER.duplicate()
	on_camera["on_camera"] = true
	assert_str(PinCut.why(on_camera, _moments(), _cards())).is_equal("camera")
	var someone_else := SOO_AH.duplicate()  # (the same words from someone else: not her moment)
	someone_else["speaker"] = "Choi Min-jun"
	assert_str(PinCut.why(someone_else, _moments(), _cards())).is_equal("ordinary")


func test_a_pin_bumps_the_minute_line_more_when_it_is_worth_keeping() -> void:
	assert_str(PinCut.bump_kind("moment")).is_equal("pin")
	assert_str(PinCut.bump_kind("ordinary")).is_equal("pin_small")
	assert_float(float(MinuteRatings.bump("pin", 1300.0, "Soo-ah's line, pinned")["height"])).is_greater(float(MinuteRatings.bump("pin_small", 1300.0, "x")["height"]))
	assert_float(float(MinuteRatings.bump("pin_small", 1300.0, "x")["height"])).is_greater(0.0)


func test_the_writers_cut_is_steady_and_yours_a_bet_on_your_pins() -> void:
	var pins := _judged()
	assert_int(PinCut.good(pins)).is_equal(2)
	var writers := PinCut.cut("writers", "time", pins)
	assert_str(str(writers["by"])).is_equal("writers")
	assert_float(float(writers["points"])).is_equal(PinCut.WRITERS)
	var mine := PinCut.cut("pd", "click", pins)
	assert_float(float(mine["points"])).is_equal_approx(2 * PinCut.WORTH_KEEPING + PinCut.ORDINARY, 0.051)  # (to a tenth)
	assert_float(float(mine["points"])).is_greater(PinCut.WRITERS)  # (two worth keeping beat the writers')
	assert_str(str(mine["words"])).contains("your cut").contains("2 of 3")
	var dull := PinCut.judged([RIDER], [], [])
	assert_float(float(PinCut.cut("pd", "click", dull)["points"])).is_less(PinCut.WRITERS)  # (an ordinary line: less)
	assert_str(str(PinCut.cut("pd", "click", [])["by"])).is_equal("writers")  # (no pins: nothing of yours to cut)
	assert_str(PinCut.crew_pick(pins)).is_equal("pd")  # (it beats the writers')
	assert_str(PinCut.crew_pick(dull)).is_equal("writers")
	# The crew's own only when it beats the writers' (3 Dec: with two pins or more, a tie or a loss every night).
	var one_good := PinCut.judged([pins[0], RIDER, RIDER], [], [])
	one_good[0]["why"] = "moment"
	assert_float(PinCut.yours(one_good)).is_equal_approx(PinCut.WRITERS, 0.01)  # (0.6 + 0.1 + 0.1: a tie)
	assert_str(PinCut.crew_pick(one_good)).is_equal("writers")
	assert_str(PinCut.log_text(mine)).contains("clicked").contains("Soo-ah (a big moment's line)")


func test_the_cut_is_a_part_of_tonights_rating() -> void:
	var night := {"peak_points": 0.5, "cards_taken_up": 3, "recent": [9.5, 9.5]}  # (off the floor: Ratings.STEP_DOWN)
	var with_cut := Ratings.score([{"kind": "cliffhanger_answered", "at": 1200}], night.merged({"cut_points": 1.3, "cut_words": "your cut (2 of 3 pins worth keeping)"}), 0.5)
	var without := Ratings.score([{"kind": "cliffhanger_answered", "at": 1200}], night, 0.5)
	assert_float(float(with_cut["rating"])).is_equal_approx(float(without["rating"]) + 1.3, 0.05)
	assert_bool(with_cut["parts"].any(func(p): return str(p[0]).contains("your cut"))).is_true()


func test_each_pin_kept_becomes_a_clip_the_best_marked() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var clips := PinCut.clips(_judged(), 6.0, "phone", dice)
	assert_int(clips.size()).is_equal(3)
	assert_int(clips.filter(func(c): return bool(c["best"])).size()).is_equal(1)
	assert_int(int(clips[2]["views"])).is_less(int(clips[0]["views"]))  # (an ordinary line draws fewer)
	assert_str(str(PinCut.best(clips)["speaker"])).is_not_equal(RIDER["speaker"])
	assert_int(int(clips[0]["seconds"])).is_greater_equal(PinCut.CLIP_KEEPING_SECONDS)
	assert_str(PinCut.views_text({"views": 3400})).is_equal("3.4K views")
	assert_str(PinCut.length_text({"seconds": 42})).is_equal("0:42")
	assert_str(PinCut.clip_tip(clips[0])).contains("keullip").contains("worth keeping")
	var on_tv := PinCut.clips(_judged(), 6.0, "network", dice)  # (clips are online: views on TV too)
	assert_int(int(on_tv[0]["views"])).is_greater(int(clips[0]["views"]))
	assert_array(PinCut.clips([], 6.0, "phone", dice)).is_empty()


func test_the_viewers_comment_on_the_most_watched_clip() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var best := {"speaker": "Han Soo-ah", "text": SOO_AH["text"], "views": 3400, "best": true}
	var board := Viewers.pick([{"kind": "sat_down", "name": "Han Soo-ah"}], {"rung": "phone", "score": 6.0, "owner": "Kim Mi-ran", "cat": "Nabi", "clip": best}, dice)
	var about_clip: Array = board["comments"].filter(func(c): return c["about"] == "clip")
	assert_int(about_clip.size()).is_equal(1)
	assert_str(str(about_clip[0]["text"])).contains("Soo-ah")
	var facts := Viewers.check_facts([{"kind": "sat_down", "name": "Han Soo-ah"}], {"rung": "phone", "score": 6.0, "owner": "Kim Mi-ran", "cat": "Nabi"}, {})
	for k in 3:  # (every one of the game's words passes the check)
		var comment: Dictionary = about_clip[0].duplicate()
		comment["text"] = Viewers.fill(str(Viewers.TEMPLATES["clip"][k]), comment, Viewers.words_info({"rung": "phone", "score": 6.0}))
		assert_str(Viewers.check(comment, facts)).is_equal("")
	assert_str(str(Viewers.ai_facts(board, {"rung": "phone", "score": 6.0})["comments"].filter(func(c): return c["about"] == "clip")[0]["happened"])).contains(SOO_AH["text"])


func test_tomorrows_previously_on_is_built_on_the_pins_only_with_your_cut() -> void:
	var facts := {"pinned": [SOO_AH, JI_WOO], "cut": "pd"}
	assert_int(Story.cut_pins(facts).size()).is_equal(2)
	assert_int(Story.cut_pins({"pinned": [SOO_AH]}).size()).is_equal(1)  # (an entry from before the choice: as ever)
	facts["cut"] = "writers"
	assert_array(Story.cut_pins(facts)).is_empty()
	assert_str(Prompts._recap_scenes_text([], {"pinned": [SOO_AH, JI_WOO], "cut": "pd"})).contains("kept 2 lines")
	assert_str(Prompts._recap_scenes_text([], {"pinned": [SOO_AH, JI_WOO], "cut": "writers"})).not_contains("kept")
	var three := {"facts": {"pinned": [SOO_AH, JI_WOO, RIDER], "cut": "writers"}, "socials": [], "viewers": {"comments": [{"viewer": "night_owl", "about": "owner", "text": "hi", "likes": 3}], "place": "live", "rung": "phone"}}
	assert_dict(Story.online_pick(three, 0.0, 0)).is_not_empty()  # (the writers' cut: their choice may end online)
	three["facts"]["cut"] = "pd"
	assert_dict(Story.online_pick(three, 0.0, 0)).is_empty()  # (three pins of yours: the beats are those)


func test_the_hangul_is_explained() -> void:
	assert_str(Glossary.hangul_tip(PinCut.WORD)).is_not_empty()
	assert_str(Glossary.hangul_tip("편집")).is_not_empty()


func test_the_choice_goes_to_the_writers_when_it_runs_out_and_greys_yours_without_pins() -> void:
	var choice: CutChoice = auto_free(CutChoice.new())
	add_child(choice)
	var got: Array = []
	choice.picked.connect(func(by, how): got.append([by, how]))
	choice.open([], [{"text": "Soo-ah: A LONG DAY", "mood": "sad"}], "S1 · EP 5", 0.05)
	assert_bool(choice.yours_card.disabled).is_true()
	assert_str(choice.yours_card.tooltip_text).contains("Pin a line")
	choice.choose("pd", "click")  # (no pins: can't)
	assert_array(got).is_empty()
	await await_millis(300)
	assert_array(got).is_equal([["writers", "time"]])


func test_a_click_lights_your_cut_and_cut_it_sends_it_once() -> void:
	var choice: CutChoice = auto_free(CutChoice.new())
	add_child(choice)
	var got: Array = []
	choice.picked.connect(func(by, how): got.append([by, how]))
	choice.open(_judged(), [], "S1 · EP 5", 60.0)
	assert_str((choice.writers_card.get_node("Box/Head/Tag") as Label).text).is_equal("✓ PICKED")
	assert_str((choice.yours_card.get_node("Box/Foot") as Label).text).contains("2 of 3")
	choice.yours_card.pressed.emit()
	assert_array(got).is_empty()  # (lit, not sent: the clock's stopped till Cut it)
	assert_bool(choice.stepped_in).is_true()
	choice.cut_button.pressed.emit()
	choice.writers_card.pressed.emit()  # (once only)
	choice.cut_button.pressed.emit()
	assert_array(got).is_equal([["pd", "click"]])
	assert_str((choice.yours_card.get_node("Box/Head/Tag") as Label).text).is_equal("✓ PICKED")


func test_the_clips_row_shows_each_clip_and_hides_with_none() -> void:
	var row: ClipsRow = auto_free(ClipsRow.new())
	add_child(row)
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var clips := PinCut.clips(_judged(), 6.0, "phone", dice)
	row.show_clips(clips, func(_who): return null)
	assert_bool(row.has_clips()).is_true()
	assert_int(row.find_child("ClipCards", true, false).get_child_count()).is_equal(3)
	assert_str((row.find_child("ClipCards", true, false).get_child(0) as Control).tooltip_text.replace("\n", " ")).contains("Soo-ah")
	row.show_clips([], func(_who): return null)
	assert_bool(row.has_clips()).is_false()


func test_enter_steps_in_and_the_choice_waits_for_a_click() -> void:
	var choice: CutChoice = auto_free(CutChoice.new())
	add_child(choice)
	var got: Array = []
	choice.picked.connect(func(by, how): got.append([by, how]))
	choice.open(_judged(), [], "S1 · EP 5", 0.2)
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	choice._unhandled_key_input(enter)
	assert_bool(choice.stepped_in).is_true()
	assert_bool(choice.countdown.visible).is_false()
	assert_str(choice.countdown_text.text).contains("take your time")
	await await_millis(500)
	assert_array(got).is_empty()  # (the clock stopped: no writers' cut by time)
	choice.bait_button.pressed.emit()
	choice.yours_card.pressed.emit()
	assert_array(got).is_empty()
	choice._unhandled_key_input(enter)  # (Enter again: Cut it)
	assert_array(got).is_equal([["pd", "click"]])
	assert_str(choice.teaser_switch).is_equal("bait")
