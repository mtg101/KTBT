extends GdUnitTestSuite
## Tests for scripts/ui/edit_suite.gd: the PD's edit suite on its own, without a night.

const EditSuite = preload("res://scripts/ui/edit_suite.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")

const TITLES := [{"hangul": "짠한 밤", "english": "A Bittersweet Night"}, {"hangul": "", "english": "Ji-ho Walks Out"}, {"hangul": "", "english": "Nabi Strikes Again"}]
const OPTIONS := [{"kind": "stays_away", "who": ["Hwang Tae-oh"], "teaser": "Will Tae-oh stay away again?"}, {"kind": "cat_strikes", "who": [], "teaser": "Will Nabi strike again?"}]

var _cuts: Array = []


func before_test() -> void:
	_cuts = []


const SCENES := [
	{"kind": "pin", "at": 1260, "text": "Kim Ji-ho: «I quit.»", "who": ["Kim Ji-ho"], "quote": {"speaker": "Kim Ji-ho", "text": "I quit."}},
	{"kind": "moment", "at": 1262, "text": "Kim Ji-ho: SHE QUIT?! (shock)", "who": ["Kim Ji-ho"], "caption": "SHE QUIT?!", "mood": "shock"},
	{"kind": "pin", "at": 1300, "text": "Lee Da-eun: «Me too.»", "who": ["Lee Da-eun"], "quote": {"speaker": "Lee Da-eun", "text": "Me too."}},
	{"kind": "happened", "at": 1380, "text": "Every stool was taken.", "who": []},
	{"kind": "happened", "at": -1, "text": "Hwang Tae-oh, a regular, didn't come in.", "who": ["Hwang Tae-oh"]},
]


func _suite() -> EditSuite:
	var suite := EditSuite.new()
	add_child(suite)
	suite.open("season 2, episode 4", TITLES, "What will Ji-ho do now?", OPTIONS, SCENES)
	suite.finished.connect(func(cut): _cuts.append(cut))
	return suite


func test_the_writers_cut_is_picked_to_start_with() -> void:
	var suite := _suite()
	assert_object(suite.find_child("CutIt", true, false)).is_not_null()
	suite.cut()
	assert_dict(_cuts[0]).is_equal({"title": TITLES[0], "title_by": "writers", "cliffhanger_by": "writers", "own_teaser": false})
	assert_str((suite.find_child("EpisodeTag", true, false) as Label).text).is_equal("S2 · EP 4")  # (its season and episode)
	assert_str((suite.find_child("EditTitle", true, false) as Label).tooltip_text).contains("pyeonjipsil")  # (its Korean, on hover)


func test_the_pd_picks_a_title_and_a_cliffhanger() -> void:
	var suite := _suite()
	suite.pick_title(1)
	suite.pick_cliffhanger(2)  # (0 is the writers': this is the second of the game's)
	suite.cut()
	assert_dict(_cuts[0]).is_equal({"title": TITLES[1], "title_by": "pd", "cliffhanger": OPTIONS[1], "cliffhanger_by": "pd", "own_teaser": false})


func test_the_pd_writes_their_own() -> void:
	var suite := _suite()
	suite.own_title.text = "Hi"
	suite.pick_title(3)
	suite.cut()
	assert_array(_cuts).is_empty()  # (too short: not cut yet)
	assert_str(suite.problem.text).contains("The title").contains("a few words")
	suite.own_title.text = "Salt and Overtime"
	suite.own_teaser.text = "will she ever tell him"
	suite.pick_cliffhanger(3)  # (your own)
	suite.cut()
	assert_dict(_cuts[0]).is_equal({"title": {"hangul": "", "english": "Salt and Overtime"}, "title_by": "pd",
		"cliffhanger": {"kind": "other", "who": [], "teaser": "will she ever tell him?"}, "cliffhanger_by": "pd", "own_teaser": true})


func test_typing_picks_your_own_and_esc_leaves_it_to_the_writers() -> void:
	var suite := _suite()
	suite.own_title.text_changed.emit("Salt")
	assert_bool((suite.find_child("Pick3", true, false) as CheckBox).button_pressed).is_true()  # (typing ticks "your own")
	suite.leave_it()
	assert_array(_cuts).is_equal([{}])
	suite.cut()  # (it's gone: once only)
	assert_int(_cuts.size()).is_equal(1)


func test_the_scenes_the_pins_ticked_and_three_at_most() -> void:
	var suite := _suite()
	assert_array(suite.ticked_scenes().map(func(s): return s["at"])).is_equal([1260, 1300])  # (the pins, ticked to start with)
	suite.tick_scene(3)
	suite.tick_scene(4)  # (a fourth: the oldest tick, the first pin, drops)
	assert_array(suite.ticked_scenes().map(func(s): return s["at"])).is_equal([1300, 1380, -1])  # (in the order they happened)
	suite.cut()
	assert_str(str(_cuts[0]["scenes_by"])).is_equal("pd")
	assert_int(_cuts[0]["scenes"].size()).is_equal(3)


func test_the_pins_as_they_were_need_no_rewrite() -> void:
	var suite := _suite()
	suite.cut()
	assert_bool(_cuts[0].has("scenes")).is_false()  # (unchanged: the writers already had the pins)
	var again := _suite()
	again.tick_scene(0, false)
	again.tick_scene(2, false)  # (nothing ticked: the writers choose)
	again.cut()
	assert_bool(_cuts[1].has("scenes")).is_false()


const LOOK := {"age_range": "20s", "hair": "long", "hair_colour": "black", "clothes": "hoodie", "colour": "charcoal", "glasses": true, "skin": 2}


func test_each_scene_has_the_faces_of_who_it_s_about() -> void:
	var suite := EditSuite.new()
	add_child(suite)
	var face := {"key": "w_20s_long_glasses", "look": LOOK}
	suite.open("season 2, episode 4", TITLES, "What will Ji-ho do now?", OPTIONS, SCENES, {"Kim Ji-ho": face, "Lee Da-eun": face})
	assert_int(suite.scenes_with_faces).is_equal(3)  # (Ji-ho's pin and moment, Da-eun's pin: the stools and Tae-oh have no face kept)
	var row := suite.find_child("SceneRow1", true, false) as HBoxContainer
	var pictured := row.find_children("SceneFace", "TextureRect", false, false)
	assert_int(pictured.size()).is_equal(1)
	assert_str(str(pictured[0].get_meta("who"))).is_equal("Kim Ji-ho")
	assert_str((pictured[0] as TextureRect).tooltip_text).contains("Kim Ji-ho")  # (who it is, on hover)
	assert_int(suite.find_child("SceneRow3", true, false).find_children("SceneFace", "TextureRect", false, false).size()).is_equal(0)
	# Still ticked and cut as ever.
	assert_array(suite.ticked_scenes().map(func(s): return s["at"])).is_equal([1260, 1300])
	suite.queue_free()


func test_an_entry_from_before_faces_were_kept_has_none() -> void:
	var suite := _suite()  # (no faces passed: as from before 22 Nov)
	assert_int(suite.scenes_with_faces).is_equal(0)
	assert_array(suite.find_children("SceneFace", "TextureRect", true, false)).is_empty()


# --- The bay's layout (the agreed mockup, docs/mockups/edit-bay.html) --------------------------

## Every panel inside the screen, above the bottom line, and the three columns side by side.
func test_the_bay_fits_the_screen_in_three_columns() -> void:
	var suite := EditSuite.new()
	add_child(suite)
	suite.open("season 2, episode 4", TITLES, "What will Ji-ho do now?", OPTIONS, SCENES, {}, {"open": 18 * 60, "close": 27 * 60})
	for _k in 3:
		await await_idle_frame()
	var columns: Array = ["EditLeft", "EditMiddle", "EditRight"].map(func(n): return suite.find_child(n, true, false) as Control)
	for k in columns.size():
		for panel in (columns[k] as Control).get_children():
			var rect := (panel as Control).get_global_rect()
			assert_bool(Rect2(0, 0, 1920, 980).encloses(rect)).override_failure_message("%s off the screen or over the buttons: %s" % [panel.name, rect]).is_true()
		if k > 0:
			assert_float((columns[k] as Control).get_global_rect().position.x).is_greater_equal((columns[k - 1] as Control).get_global_rect().end.x)
	for button in ["CutIt", "WritersHaveIt"]:
		assert_bool(Rect2(0, 980, 1920, 100).encloses((suite.find_child(button, true, false) as Control).get_global_rect())).is_true()  # (along the bottom)
	assert_object(suite.find_child("HoursPanel", true, false)).is_not_null()  # (tonight's hours, on the right)
	suite.queue_free()


## A long night's scenes scroll inside their panel; the screen doesn't grow.
func test_a_long_nights_scenes_scroll_inside_their_panel() -> void:
	var many: Array = []
	for k in 40:
		many.append({"kind": "happened", "at": 1080 + k * 12, "text": "Something happened, number %d, at the counter, with a long line of words to wrap." % k, "who": []})
	var suite := EditSuite.new()
	add_child(suite)
	suite.open("season 1, episode 2", TITLES, "Will he?", [], many)
	for _k in 3:
		await await_idle_frame()
	var panel := suite.find_child("PreviouslyPanel", true, false) as Control
	assert_float(panel.get_global_rect().end.y).is_less_equal(958.5)
	var scroll := suite.find_child("SceneScroll", true, false) as ScrollContainer
	assert_float((scroll.get_child(0) as Control).size.y).is_greater(scroll.size.y)  # (more than it shows: it scrolls)
	suite.queue_free()


## The strip has a dot for each scene with a time (a comment at closing); a click on one ticks it,
## counted as from the strip; a click on a row, from the list.
func test_ticking_from_the_strip_or_the_list_is_counted() -> void:
	var suite := _suite()
	assert_int(suite.find_children("StripDot*", "Button", true, false).size()).is_equal(4)  # (Tae-oh not coming in has no time)
	(suite.find_child("StripDot3", true, false) as Button).pressed.emit()  # (the full house)
	assert_array(suite.ticked_scenes().map(func(s): return s["at"])).is_equal([1260, 1300, 1380])
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	suite._on_row_input(click, 0)  # (a click on the first pin's row: unticked)
	assert_array(suite.ticked_scenes().map(func(s): return s["at"])).is_equal([1300, 1380])
	suite.tick_scene(1)  # (as a test or the autopilot does: not the PD's click, not counted)
	assert_dict(suite.used()).is_equal({"strip": 1, "list": 1, "filters": {}})
	suite.leave_it()


## The filters show one kind (with how many of each); none of a kind, its filter can't be used.
func test_the_filters_show_one_kind_and_are_counted() -> void:
	var suite := _suite()
	assert_str((suite.find_child("Filter_all", true, false) as Button).text).is_equal("All 5")
	assert_str((suite.find_child("Filter_pin", true, false) as Button).text).is_equal("Pins 2")
	assert_bool((suite.find_child("Filter_post", true, false) as Button).disabled).is_true()  # (no posts last night)
	(suite.find_child("Filter_pin", true, false) as Button).pressed.emit()
	assert_str(suite.showing()).is_equal("pin")
	var shown: Array = range(SCENES.size()).filter(func(k): return (suite.find_child("SceneLit%d" % k, true, false) as Control).visible)
	assert_array(shown).is_equal([0, 2])
	assert_bool(suite.show_only("post")).is_false()
	suite.show_only("all")
	assert_dict(suite.used()["filters"]).is_equal({"pin": 1, "all": 1})
	suite.leave_it()


## The cut's slots and the title card on the right follow the picks.
func test_the_slots_and_the_title_card_follow_the_picks() -> void:
	var suite := _suite()
	assert_str((suite.find_child("OnAirHangul", true, false) as Label).text).is_equal("짠한 밤")
	assert_str((suite.find_child("OnAirHangul", true, false) as Label).tooltip_text).contains("jjanhan")  # (its Korean, on hover)
	assert_str((suite.find_child("OnAirTitle", true, false) as Label).text).is_equal("A Bittersweet Night")
	assert_str((suite.find_child("OnAirTeaser", true, false) as Label).text).is_equal("«What will Ji-ho do now?»")
	assert_str((suite.find_child("CutCount", true, false) as Label).text).starts_with("2 of 3")
	assert_str((suite.find_child("CutMadeOf", true, false) as Label).text).contains("2 scenes, all your pins").contains("the writers' title and cliffhanger")
	var slot_words: Array = (suite.find_child("CutSlot0", true, false) as Control).find_children("*", "Label", true, false).map(func(l): return (l as Label).text)
	assert_bool(slot_words.has("1 · 9:00PM")).is_true()
	suite.pick_title(1)
	suite.pick_cliffhanger(1)
	suite.tick_scene(3)
	assert_bool((suite.find_child("OnAirHangul", true, false) as Label).visible).is_false()
	assert_str((suite.find_child("OnAirTitle", true, false) as Label).text).is_equal("Ji-ho Walks Out")
	assert_str((suite.find_child("OnAirTeaser", true, false) as Label).text).is_equal("«Will Tae-oh stay away again?»")
	assert_str((suite.find_child("CutMadeOf", true, false) as Label).text).contains("3 scenes, your pick").contains("your title and cliffhanger")
	suite.leave_it()


func test_what_the_pd_used_in_the_suite_in_the_stats() -> void:
	assert_str(NightStats.edit_use_text({"strip": 2, "list": 1, "filters": {"pin": 1, "post": 2}})).is_equal("ticked from the strip 2, the list 1 · filters post 2 · pin 1")
	assert_str(NightStats.edit_use_text({})).is_equal("ticked from the strip 0, the list 0 · filters none")
	var stats := NightStats.new()
	stats.story = {"edit": {"stepped_in": "loading", "title_by": "pd", "cliffhanger_by": "writers", "title": "A Night", "used": {"strip": 1, "list": 0, "filters": {"moment": 1}}}}
	assert_str(stats.panel_text(0, 0)).contains("ticked from the strip 1, the list 0 · filters moment 1")
