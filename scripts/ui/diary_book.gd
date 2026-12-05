extends Control
## The owner's diary as a book: a page at a time (see diary_page.gd), opening at the latest
## night, with Older and Newer to flip through (or the arrow keys), and Close (or Esc). Over a
## dimmed screen: from the bar's Diary button during a night, or a bar's Diary button on the
## title screen. Shows whatever entries it's given (SaveStore.record_diary's), so "Previously
## on…" can open it at the night it's recapping too. Each entry's posts (ui/social_feed.gd) round
## the page, as at 3am. A season that's ended has its page (ui/season_page.gd: its episodes, their
## ratings and the verdict) after its last episode, as at 3am after a finale.

const DiaryPage = preload("res://scripts/ui/diary_page.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const SocialFeed = preload("res://scripts/ui/social_feed.gd")
const SeasonPage = preload("res://scripts/ui/season_page.gd")
const ShowSeasons = preload("res://scripts/rules/show_seasons.gd")

signal closed

var _entries: Array = []  # the pages, in order: diary entries, and {"season_page": a season kept} after each season's last night
var _diary: Array = []  # (the entries alone, for a season's rows)
var _bar_name := ""
var _season: SeasonPage  # a season's page, in the diary page's place
var _whose := ""
var _at := 0
var _page: Control
var _older: Button
var _newer: Button
var _where: Label
var _feed: Control  # the entry's posts, round the page
var _bar_id := ""  # whose pictures the posts' snapshots are


func _init() -> void:
	name = "DiaryBook"
	add_to_group("esc_closes")  # (Esc closes the book first, not the menu: ui/game_menu.gd)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # the book's open: nothing behind it gets clicked
	z_index = 30
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	centre.add_child(column)
	_page = DiaryPage.new()
	_page.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_page)
	_season = SeasonPage.new()
	_season.name = "BookSeasonPage"
	_season.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_season.visible = false
	column.add_child(_season)
	column.move_child(_season, _page.get_index() + 1)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	column.add_child(buttons)
	_older = _button("DiaryOlder", "◀ Older", _flip.bind(-1))
	buttons.add_child(_older)
	_where = Label.new()
	_where.name = "DiaryWhere"
	_where.custom_minimum_size = Vector2(200, 0)
	_where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_where.add_theme_font_size_override("font_size", 20)
	_where.add_theme_color_override("font_color", Ktv.LIGHT)
	buttons.add_child(_where)
	_newer = _button("DiaryNewer", "Newer ▶", _flip.bind(1))
	buttons.add_child(_newer)
	buttons.add_child(_button("DiaryClose", "Close", close))
	_feed = SocialFeed.new()
	add_child(_feed)


## Opens the book at an entry (the latest, unless told which night). bar_id: whose save the
## posts' pictures are beside. seasons: the show's ended seasons (show["seasons"]), each one's
## page after its last night; bar_name: for their heading.
func open(entries: Array, whose: String, night: int = -1, bar_id: String = "", seasons: Array = [], bar_name: String = "") -> void:
	_bar_id = bar_id
	_bar_name = bar_name
	_diary = entries.duplicate()
	_diary.sort_custom(func(a, b): return int(a.get("night", 0)) < int(b.get("night", 0)))
	_entries = with_seasons(_diary, seasons)
	_whose = whose
	_at = _entries.size() - 1
	for k in _entries.size():
		if int(_entries[k].get("night", 0)) == night:
			_at = k
	Ambience.screen("screen_page", "the diary book opened")
	_show_page()


func close() -> void:
	closed.emit()
	queue_free()


## Whose posts are round the page.
func posters() -> Array:
	return _feed.posters()


func showing_night() -> int:
	return int(_entries[_at].get("night", 0)) if not _entries.is_empty() else 0


## Whether a season's page is showing (and which season, else 0).
func showing_season() -> int:
	return int(_entries[_at]["season_page"].get("season", 0)) if not _entries.is_empty() and _entries[_at].has("season_page") else 0


## The book's pages: the diary entries in order, each ended season's page after its last night
## (a season with no entry in the book goes at the end of where its nights would be).
static func with_seasons(diary: Array, seasons: Array) -> Array:
	var pages: Array = []
	var left := seasons.filter(func(kept): return not (kept.get("nights", []) as Array).is_empty())
	for entry in diary:
		pages.append(entry)
		for kept in left.duplicate():
			if int(entry.get("night", 0)) >= int((kept["nights"] as Array).max()):
				pages.append({"season_page": kept})
				left.erase(kept)
	for kept in left:
		pages.append({"season_page": kept})
	return pages


func _flip(by: int) -> void:
	var was := _at
	_at = clampi(_at + by, 0, maxi(0, _entries.size() - 1))
	if _at != was:
		Ambience.screen("screen_page", "the diary book: a page turned")
	_show_page()


func _show_page() -> void:
	if _entries.is_empty():
		_page.show_entry({"text": "Nothing written yet: the first entry comes at 3am.", "stamp": "soju", "season": 1, "season_episode": 1}, _whose)
	elif _entries[_at].has("season_page"):
		var kept: Dictionary = _entries[_at]["season_page"]
		_season.show_season(ShowSeasons.recap_rows(kept.get("nights", []), kept.get("ratings", []), _diary), kept, _bar_name)
	else:
		_page.show_entry(_entries[_at], _whose)
	var on_season: bool = not _entries.is_empty() and _entries[_at].has("season_page")
	_page.visible = not on_season
	_season.visible = on_season
	_feed.show_posts([] if _entries.is_empty() or on_season else _entries[_at].get("socials", []), _bar_id, {} if _entries.is_empty() or on_season else _entries[_at].get("viewers", {}))
	_older.disabled = _at <= 0
	_newer.disabled = _at >= _entries.size() - 1
	_where.text = "%d of %d" % [_at + 1, _entries.size()] if not _entries.is_empty() else ""


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_LEFT:
			_flip(-1)
		KEY_RIGHT:
			_flip(1)
		KEY_ESCAPE:
			close()
		_:
			return
	get_viewport().set_input_as_handled()


func _button(button_name: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = text
	button.custom_minimum_size = Vector2(150, 48)
	button.pressed.connect(action)
	return button
