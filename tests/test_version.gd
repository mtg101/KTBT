extends GdUnitTestSuite
## Tests for scripts/rules/version.gd and ui/version_tag.gd: the game's version agrees with
## project.godot and CHANGELOG.md, and shows itself with when it was released and its notes.

const Version = preload("res://scripts/rules/version.gd")
const VersionTag = preload("res://scripts/ui/version_tag.gd")
const GameMenu = preload("res://scripts/ui/game_menu.gd")


func test_the_number_is_project_godots() -> void:
	assert_str(Version.number()).is_equal(str(ProjectSettings.get_setting("application/config/version")))
	assert_bool(RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+$").search(Version.number()) != null).is_true()


func test_the_changelogs_newest_entry_is_this_version() -> void:
	# A new version: its number in project.godot, RELEASED and STAGE, and CHANGELOG's top entry.
	var changelog := FileAccess.get_file_as_string("res://CHANGELOG.md")
	var first := RegEx.create_from_string("(?m)^## ([^\r\n]+)").search(changelog)  # (not its line end: a Windows checkout has \r\n)
	assert_object(first).is_not_null()
	assert_str(first.get_string(1)).is_equal("v%s: %s (%s)" % [Version.number(), Version.STAGE, Version.released_words()])


func test_it_reads_as_a_version_with_its_day_and_notes() -> void:
	assert_str(Version.label()).is_equal("v%s · %s" % [Version.number(), Version.STAGE])
	assert_str(Version.released_words("2026-12-08")).is_equal("8 December 2026")
	assert_str(Version.notes_link()).is_equal("https://github.com/mtg101/KTBT/releases/tag/v" + Version.number())
	var hover := Version.hover()
	assert_str(hover).contains(Version.released_words())
	assert_str(hover).contains(Version.notes_link().trim_prefix("https://"))  # (on a line of its own: the link isn't broken)
	assert_str(Version.card()["title"]).is_equal("KTBT v" + Version.number())  # (its hover a card: 8 Dec)


func test_the_menu_shows_it_as_a_link() -> void:
	var menu: GameMenu = auto_free(GameMenu.new())
	menu.build(Vector2(1920, 1080), "in a test")
	var tag := menu.find_child("MenuVersion", true, false) as LinkButton
	assert_object(tag).is_not_null()
	assert_str(tag.text).is_equal(Version.label())
	assert_str(tag.tooltip_text).is_equal(Version.hover())
	assert_that(tag.get_meta("hover_card")).is_equal(Version.card())
	assert_bool(tag.pressed.is_connected(VersionTag.open_notes)).is_true()
