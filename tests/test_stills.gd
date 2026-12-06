extends GdUnitTestSuite
## Tests for the stills for Claude to look at (scripts/stills.gd, -- --stills): how often the
## command line asks for, the stills' names (in order, the night's clock or the screen), and the
## contact sheet (a grid, left to right, top to bottom). Taking them needs a window, so not here.

const Stills = preload("res://scripts/stills.gd")


func test_how_often_the_command_line_asks() -> void:
	assert_float(Stills.every_from(PackedStringArray(["--autoplay=2"]))).is_equal(0.0)  # (not asked: none)
	assert_float(Stills.every_from(PackedStringArray(["--stills"]))).is_equal(Stills.EVERY)
	assert_float(Stills.every_from(PackedStringArray(["--hours=21-24", "--stills=2"]))).is_equal(2.0)
	assert_float(Stills.every_from(PackedStringArray(["--stills=often"]))).is_equal(Stills.EVERY)  # (not a number: the default)
	assert_float(Stills.every_from(PackedStringArray(["--stills=0"]))).is_equal(Stills.SHORTEST)


func test_full_size_when_asked() -> void:
	assert_bool(Stills.full_from(PackedStringArray(["--stills=3", "--stills-full"]))).is_true()
	assert_bool(Stills.full_from(PackedStringArray(["--stills"]))).is_false()
	var into := "user://test_stills_full/"
	_clear(into)
	var stills := Stills.new()
	stills.scale = 1.0
	assert_bool(stills.start_saving(into)).is_true()
	var image := Image.create(192, 108, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.2, 0.4, 0.6))
	stills.add_still(image, null, "Title")
	stills.finish()
	stills.free()
	assert_int(Image.load_from_file(into + "00001_title.png").get_width()).is_equal(192)  # (its own size)
	_clear(into)


func test_the_stills_names() -> void:
	assert_str(Stills.still_name(7, 21 * 60 + 34, "Visit")).is_equal("00007_21-34.png")
	assert_str(Stills.still_name(12, null, "Title")).is_equal("00012_title.png")
	assert_str(Stills.still_name(1, null, "")).is_equal("00001_game.png")


func test_a_contact_sheet_left_to_right_top_to_bottom() -> void:
	var images: Array[Image] = []
	for i in Stills.SHEET_OF:
		var image := Image.create(96, 54, false, Image.FORMAT_RGBA8)
		image.fill(Color(i / 16.0, 0.0, 1.0 - i / 16.0))
		images.append(image)
	var sheet := Stills.sheet(images)
	assert_int(sheet.get_width()).is_equal(Stills.THUMB.x * Stills.SHEET_COLUMNS)
	assert_int(sheet.get_height()).is_equal(Stills.THUMB.y * 4)
	for i in [0, 3, 4, 15]:
		@warning_ignore("integer_division")
		var middle := Vector2i((i % Stills.SHEET_COLUMNS) * Stills.THUMB.x, (i / Stills.SHEET_COLUMNS) * Stills.THUMB.y) + Stills.THUMB / 2
		assert_float(sheet.get_pixelv(middle).r).is_equal_approx(i / 16.0, 0.02)
	# A short last sheet: only the rows it needs.
	assert_int(Stills.sheet(images.slice(0, 5)).get_height()).is_equal(Stills.THUMB.y * 2)


func test_saved_in_order_and_the_last_sheet_at_the_end() -> void:
	var into := "user://test_stills/"
	_clear(into)
	var stills := Stills.new()
	assert_bool(stills.start_saving(into)).is_true()
	for i in 20:
		var image := Image.create(192, 108, false, Image.FORMAT_RGBA8)
		image.fill(Color(0.2, 0.4, 0.6))
		stills.add_still(image, 21 * 60 + i, "")
	stills.finish()  # (as the game quits: what's queued saved, then the last sheet)
	stills.free()
	var files := Array(DirAccess.get_files_at(into))
	assert_int(files.filter(func(f): return not str(f).begins_with("sheet")).size()).is_equal(20)
	assert_bool(files.has("00001_21-00.png") and files.has("00020_21-19.png")).is_true()
	assert_bool(files.has("sheet_0001.png") and files.has("sheet_0002.png")).is_true()  # (16, then the last 4)
	var still := Image.load_from_file(into + "00020_21-19.png")
	assert_int(still.get_width()).is_equal(96)  # (half size)
	assert_int(Image.load_from_file(into + "sheet_0002.png").get_height()).is_equal(Stills.THUMB.y)
	_clear(into)


func _clear(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for f in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + f)
