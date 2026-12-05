extends GdUnitTestSuite
## Tests for scripts/ui/summary_page.gd: the end of the night's page, built on its own: its pieces
## where the tent looks for them (by name), hidden but the diary and another night, its buttons
## in order, each one's signal, and the pictures made after closing.

const SummaryPage = preload("res://scripts/ui/summary_page.gd")


func _page() -> SummaryPage:
	var page: SummaryPage = auto_free(SummaryPage.new())
	page.build(Vector2(1920, 1080))
	return page


## Its pieces, by the names the tent and the tests find them by; at 3am it's hidden till shown,
## over the stage; the buttons in order, only another night's and closing the bar showing.
func test_its_pieces() -> void:
	var page := _page()
	assert_str(page.name).is_equal("NightSummary")
	assert_bool(page.visible).is_false()
	assert_int(page.z_index).is_equal(25)
	assert_float(page.position.x).is_equal((1920 - SummaryPage.WIDTH) / 2)
	for each in ["DiaryPage", "SeasonPage", "BackstageNote", "BackstageShoot", "ShootLatest", "ShootCaption", "ShootStrip",
			"PutOffFacesButton", "SeasonButton", "SeasonSetupButton", "RecastButton", "NextNightButton", "SummaryLeaveButton"]:
		assert_object(page.find_child(each, true, false)).override_failure_message(each).is_not_null()
	var row := page.next_night.get_parent()
	var order: Array = row.get_children().map(func(b): return str(b.name))
	assert_array(order).is_equal(["PutOffFacesButton", "SeasonButton", "SeasonSetupButton", "RecastButton", "NextNightButton", "SummaryLeaveButton"])
	var showing: Array = row.get_children().filter(func(b): return b.visible).map(func(b): return str(b.name))
	assert_array(showing).is_equal(["NextNightButton", "SummaryLeaveButton"])
	assert_bool(page.season_page.visible).is_false()
	assert_bool(page.shoot.visible).is_false()


## Each button says so, once.
func test_its_buttons() -> void:
	var page := _page()
	var heard: Array = []
	page.next_night_pressed.connect(func(): heard.append("next"))
	page.season_toggled.connect(func(): heard.append("season"))
	page.season_setup_pressed.connect(func(): heard.append("setup"))
	page.recast_pressed.connect(func(): heard.append("recast"))
	page.put_off_pressed.connect(func(): heard.append("put_off"))
	page.leave_pressed.connect(func(): heard.append("leave"))
	for button in [page.next_night, page.season_button, page.season_setup_button, page.recast_button, page.put_off_button, page.leave_button]:
		button.pressed.emit()
	assert_array(heard).is_equal(["next", "season", "setup", "recast", "put_off", "leave"])


## A picture made after closing: its size, kept in proportion, its hover.
func test_a_picture() -> void:
	var shown: TextureRect = auto_free(SummaryPage.picture(null, SummaryPage.SHOOT_BIG, "Kim Ji-ho, laughing"))
	assert_vector(shown.custom_minimum_size).is_equal(SummaryPage.SHOOT_BIG)
	assert_int(shown.stretch_mode).is_equal(TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
	assert_str(shown.tooltip_text).contains("Kim Ji-ho")
