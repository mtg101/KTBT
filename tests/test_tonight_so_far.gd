extends GdUnitTestSuite
## Tests for scripts/rules/tonight_so_far.gd: tonight's cards, kept in mind (28 Nov: events
## getting forgotten, the ex walking past gone from the talk a few lines on).

const TonightSoFar = preload("res://scripts/rules/tonight_so_far.gd")


func _played(card: String, at: int, happened: String) -> Dictionary:
	return {"kind": "plant_played", "card": card, "at": at, "happened": happened}


func test_the_newest_cards_of_the_last_hour_oldest_first() -> void:
	var timeline := [_played("rain", 1100, "It's raining."), {"kind": "sat_down", "at": 1110}, _played("ex_walks_past", 1150, "Jae-moon's ex walks past."),
		_played("noraebang", 1160, "A song drifts over."), _played("phone", 1170, "Min-ji's phone rings."), _played("text", 1175, "A text.")]
	var found := TonightSoFar.recent(timeline, 1180)
	assert_array(found.map(func(c): return c["card"])).is_equal(["noraebang", "phone", "text"])  # (the newest 3; the rain's gone, an hour and more on)
	assert_int(int(found[0]["ago"])).is_equal(20)
	assert_array(TonightSoFar.recent(timeline, 1180, 1165).map(func(c): return c["card"])).is_equal(["phone", "text"])  # (came in after the song)
	assert_array(TonightSoFar.recent(timeline, 1300)).is_empty()  # (faded by game time, not lines)


func test_the_shows_own_business_is_never_in_it() -> void:
	var timeline := [_played("cue_card", 1100, "Behind the camera, the PD holds up a cue card."), _played("ppl", 1101, "A crew member slips a can onto the table."),
		_played("interview", 1102, "Off camera, the PD asks."), _played("regular_in", 1103, "The PD rang."), _played("rain", 1104, "")]
	assert_array(TonightSoFar.recent(timeline, 1110)).is_empty()
	assert_str(TonightSoFar.text(timeline, 1110)).is_equal("")


func test_how_long_ago_in_words() -> void:
	assert_str(TonightSoFar.ago_words(1)).is_equal("just now")
	assert_str(TonightSoFar.ago_words(4)).is_equal("about 5 minutes ago")
	assert_str(TonightSoFar.ago_words(19)).is_equal("about 20 minutes ago")
	assert_str(TonightSoFar.ago_words(31)).is_equal("about half an hour ago")
	assert_str(TonightSoFar.ago_words(55)).is_equal("about an hour ago")


func test_the_prompts_block() -> void:
	var text := TonightSoFar.text([_played("ex_walks_past", 1150, "Someone walks past outside the tarp, and Jae-moon freezes: it's his ex, walking a dog.")], 1170)
	assert_str(text).starts_with("TONIGHT SO FAR").contains("- About 20 minutes ago: Someone walks past outside the tarp, and Jae-moon freezes")


func test_asked_about_later_once_and_at_their_goodbye() -> void:
	assert_bool(TonightSoFar.recalled("ex_walks_past")).is_true()
	assert_bool(TonightSoFar.recalled("round_on")).is_false()
	assert_bool(TonightSoFar.recalled("cue_card")).is_false()
	assert_float(TonightSoFar.recall_at(1200, 0.0)).is_equal(1200.0 + TonightSoFar.RECALL_FROM)
	assert_float(TonightSoFar.recall_at(1200, 1.0)).is_equal(1200.0 + TonightSoFar.RECALL_TO)
	assert_str(TonightSoFar.recall_note("Jae-moon's ex walks past.", 40)).starts_with("About 40 minutes ago: Jae-moon's ex walks past.").contains("once")
	assert_str(TonightSoFar.goodbye_note([])).is_equal("")
	assert_str(TonightSoFar.goodbye_note(["A.", "B.", "C."])).starts_with("Earlier tonight: B. C.")  # (the last two)
