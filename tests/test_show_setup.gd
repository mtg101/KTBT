extends GdUnitTestSuite
## Tests for scripts/ui/show_setup.gd: the production meeting (방송 준비) on its own, without a
## new bar being made: laid out as the agreed mockup (docs/mockups/production-meeting.html).

const ShowSetup = preload("res://scripts/ui/show_setup.gd")
const Ladder = preload("res://scripts/rules/ladder.gd")
const SetupChoices = preload("res://scripts/rules/setup_choices.gd")


func _screen() -> ShowSetup:
	var screen := ShowSetup.new()
	add_child(screen)
	screen.open({"rung": Ladder.FIRST})
	return screen


func _face() -> Texture2D:
	var image := Image.create(64, 80, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)


## The ladder's three rungs side by side, the casting photos below, the call sheet on the right,
## all inside the screen and above the bottom line.
func test_it_fits_the_screen_as_the_mockup_lays_it_out() -> void:
	var screen := _screen()
	screen.show_casting({"status": "ready", "faces": [{"texture": _face(), "score": 0.1}, {"texture": _face(), "score": 0.2}, {"texture": _face(), "score": 0.3}], "pick": 0,
		"can_reshoot": true, "owner": "Lee Eun-yong", "regulars": "Now the regulars' photos...", "bar": "Haneul Pocha", "regulars_done": 2, "regulars_of": 4})
	for _k in 3:
		await await_idle_frame()
	var panels: Array = ["LadderPanel", "CastingPanel", "CallSheet", "CameraPanel", "SeasonPanel", "ContentPanel", "OwnerBarPanel"].map(func(n): return (screen.find_child(n, true, false) as Control).get_global_rect())
	for rect in panels:
		assert_bool(Rect2(0, 0, 1920, 980).encloses(rect)).override_failure_message("a panel off the screen or over the button: %s" % rect).is_true()
	assert_bool(panels[0].intersects(panels[2])).is_false()
	assert_bool(panels[1].intersects(panels[2])).is_false()
	assert_float(panels[1].position.y).is_greater_equal(panels[0].end.y)  # (the casting photos under the ladder)
	for k in range(3, panels.size()):  # (more of the setup: beside the photos, under the ladder, clear of the sheet and each other)
		assert_bool(panels[k].intersects(panels[1]) or panels[k].intersects(panels[2]) or panels[k].intersects(panels[0])).override_failure_message("panel %d overlaps" % k).is_false()
		for j in range(3, k):
			assert_bool(panels[k].intersects(panels[j])).override_failure_message("panels %d and %d overlap" % [j, k]).is_false()
	var rungs: Array = Ladder.RUNGS.map(func(r): return (screen.find_child("RungPanel_%s" % r["id"], true, false) as Control).get_global_rect())
	for k in range(1, rungs.size()):
		assert_float(rungs[k].position.x).is_greater_equal(rungs[k - 1].end.x)  # (side by side, lowest first)
		assert_float(rungs[k].position.y).is_equal_approx(rungs[0].position.y, 1.0)
	assert_bool(panels[0].encloses(rungs[-1])).is_true()
	assert_bool(Rect2(0, 980, 1920, 100).encloses((screen.find_child("SetupDone", true, false) as Control).get_global_rect())).is_true()
	screen.queue_free()


## The game's pick marked; the picked rung framed in the camera's red; a click on its panel picks it.
func test_the_rungs_are_panels_and_the_picked_one_is_framed() -> void:
	var screen := _screen()
	assert_object(screen.find_child("GamePick", true, false)).is_not_null()
	assert_object((screen.find_child("RungPanel_phone", true, false) as Node).find_child("GamePick", true, false)).is_not_null()  # (on the phone stream)
	assert_str((screen.find_child("Word_network", true, false) as Label).text).is_equal("시청률 ratings")
	assert_str((screen.find_child("Word_network", true, false) as Label).tooltip_text).contains("sicheongnyul")  # (its Korean, on hover)
	var framed := func(id: String) -> int: return ((screen.find_child("RungPanel_%s" % id, true, false) as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat).border_width_left
	assert_int(framed.call("phone")).is_equal(3)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	(screen.find_child("RungPanel_video", true, false) as Control).gui_input.emit(click)
	assert_str(str(screen.choices()["rung"])).is_equal("video")
	assert_int(framed.call("video")).is_equal(3)
	assert_int(framed.call("phone")).is_equal(1)
	assert_str((screen.find_child("SheetValue_starts", true, false) as Label).text).is_equal("Online video channel")  # (the call sheet follows)
	screen.done()


## The call sheet fills in as the bar's made: its name, the owner, the casting photos, the regulars'.
func test_the_call_sheet_fills_in_as_it_comes() -> void:
	var screen := _screen()
	var value := func(row: String) -> String: return (screen.find_child("SheetValue_%s" % row, true, false) as Label).text
	assert_str(value.call("bar")).is_equal("being named…")
	assert_str(value.call("starts")).is_equal("Phone stream")
	assert_str(value.call("season")).is_equal("%d episodes" % Ladder.EPISODES)
	assert_str(value.call("camera")).is_equal("The game's pick")
	assert_str(value.call("content")).is_equal("Standard (15+)")
	assert_str(value.call("kind")).is_equal("Surprise me")
	assert_str(value.call("look")).is_equal("The AI's choice")
	screen.show_casting({"status": "shooting", "owner": "Lee Eun-yong", "bar": "Haneul Pocha"})
	assert_str(value.call("bar")).is_equal("Haneul Pocha")
	assert_str(value.call("owner")).is_equal("Lee Eun-yong")
	assert_str(value.call("casting")).is_equal("being taken…")
	screen.show_casting({"status": "ready", "faces": [{"texture": _face(), "score": 0.1}, {"texture": _face(), "score": 0.2}, {"texture": _face(), "score": 0.3}], "pick": 1,
		"owner": "Lee Eun-yong", "bar": "Haneul Pocha", "regulars": "Now the regulars' photos...", "regulars_done": 2, "regulars_of": 4})
	assert_str(value.call("casting")).is_equal("3 taken, 1 picked")
	assert_str(value.call("regulars")).is_equal("2 of 4 photographed")
	assert_str((screen.find_child("CastingRegulars", true, false) as Label).text).is_equal("Now the regulars' photos...")  # (beside Three more)
	assert_int(((screen.find_child("CastingFrame_1", true, false) as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat).border_width_left).is_equal(5)  # (the pick, in red)
	screen.done()


## The game's own picks ticked to start with; each choice changes its call sheet row, and comes
## back in what's chosen (SetupChoices' setup).
func test_more_of_the_setup_and_its_call_sheet_rows() -> void:
	var screen := _screen()
	var value := func(row: String) -> String: return (screen.find_child("SheetValue_%s" % row, true, false) as Label).text
	assert_dict(screen.choices()).is_equal(SetupChoices.defaults())
	assert_bool((screen.find_child("Pick_episodes_8", true, false) as CheckBox).button_pressed).is_true()
	assert_bool((screen.find_child("Pick_content_standard", true, false) as CheckBox).button_pressed).is_true()
	assert_bool((screen.find_child("Pick_relation_game", true, false) as CheckBox).button_pressed).is_true()
	screen.pick_choice("episodes", 4)
	screen.pick_choice("content", "late_night")
	screen.pick_choice("relation", "nephew")
	screen.pick_menu("sign", "neon")
	screen.pick_menu("touch", "lanterns")
	assert_str(value.call("season")).is_equal("4 episodes")
	assert_str(value.call("content")).is_equal("Late night (19+)")
	assert_str(value.call("camera")).is_equal("The nephew")
	assert_str(value.call("look")).is_equal("Neon, lanterns")
	assert_str((screen.find_child("SetupDone", true, false) as Button).text).is_equal("Start the show  (Enter)")
	screen.pick_menu("gender", "man")
	screen.pick_menu("type", "gruff")
	assert_str(value.call("kind")).is_equal("A man, gruff")
	assert_str((screen.find_child("SetupDone", true, false) as Button).text).is_equal("Recast the owner  (Enter)")  # (a change to the owner recasts them)
	var chosen := screen.choices()
	assert_int(int(chosen["episodes"])).is_equal(4)
	assert_str(str(chosen["content"])).is_equal("late_night")
	assert_str(str(chosen["relation"])).is_equal("nephew")
	assert_dict(chosen["owner"]).is_equal({"gender": "man", "age": "", "type": "gruff"})
	assert_dict(chosen["look"]).is_equal({"sign": "neon", "shape": "", "tarp": "", "touch": "lanterns"})
	assert_str((screen.find_child("Pick_content_family", true, false) as CheckBox).tooltip_text).contains("12세+")  # (each level explained on hover)
	screen.done()


## Between seasons (3am after a finale): only the season's length and the content setting can
## change; the rest is the bar's, shown as it is and locked.
func test_between_seasons_the_rest_is_locked() -> void:
	var screen := ShowSetup.new()
	add_child(screen)
	var now := SetupChoices.tidy({"rung": "video", "relation": "niece", "episodes": 8, "content": "standard",
		"owner": {"gender": "woman", "age": "60s", "type": "warm"}, "look": {"sign": "wood", "shape": "classic", "tarp": "red", "touch": "radio"}})
	screen.open(now, 3)
	screen.show_names("Haneul Pocha", "Lee Eun-yong")
	assert_str((screen.find_child("SetupTag", true, false) as Label).text).is_equal("BEFORE S3 · EP 1")
	assert_str((screen.find_child("SetupDone", true, false) as Button).text).is_equal("Start season 3  (Enter)")
	assert_bool((screen.find_child("Rung_phone", true, false) as CheckBox).disabled).is_true()
	assert_bool((screen.find_child("Pick_relation_niece", true, false) as CheckBox).disabled).is_true()
	assert_bool((screen.find_child("Menu_gender", true, false) as OptionButton).disabled).is_true()
	assert_bool((screen.find_child("Pick_episodes_12", true, false) as CheckBox).disabled).is_false()
	assert_str((screen.find_child("SheetValue_bar", true, false) as Label).text).is_equal("Haneul Pocha")
	assert_str((screen.find_child("SheetValue_kind", true, false) as Label).text).is_equal("A woman in her 60s, warm")
	screen.pick_choice("episodes", 12)
	screen.pick_choice("content", "family")
	var chosen := screen.choices()
	assert_int(int(chosen["episodes"])).is_equal(12)
	assert_str(str(chosen["content"])).is_equal("family")
	assert_str(str(chosen["rung"])).is_equal("video")  # (unchanged)
	assert_dict(chosen["owner"]).is_equal(now["owner"])
	screen.done()
