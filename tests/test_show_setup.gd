extends GdUnitTestSuite
## Tests for scripts/ui/show_setup.gd: the production meeting (방송 준비) on its own, without a
## new bar being made: laid out as the agreed mockup (docs/mockups/production-meeting.html).

const ShowSetup = preload("res://scripts/ui/show_setup.gd")
const Ladder = preload("res://scripts/rules/ladder.gd")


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
	var panels: Array = ["LadderPanel", "CastingPanel", "CallSheet"].map(func(n): return (screen.find_child(n, true, false) as Control).get_global_rect())
	for rect in panels:
		assert_bool(Rect2(0, 0, 1920, 980).encloses(rect)).override_failure_message("a panel off the screen or over the button: %s" % rect).is_true()
	assert_bool(panels[0].intersects(panels[2])).is_false()
	assert_bool(panels[1].intersects(panels[2])).is_false()
	assert_float(panels[1].position.y).is_greater_equal(panels[0].end.y)  # (the casting photos under the ladder)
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
	assert_dict(screen.choices()).is_equal({"rung": "video"})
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
	assert_object(screen.find_child("Sheet_camera", true, false)).is_null()  # (no row for a choice that isn't there yet)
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
