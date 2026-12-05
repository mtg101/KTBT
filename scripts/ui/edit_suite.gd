extends Control
## The edit bay (편집실): the PD steps in to cut last night's episode before "Previously on…" airs
## (from the loading screen, mid-recap, or early in the night: see bar/next_episode.gd step_in). Full
## screen, with the writers' cut already picked, so the PD only changes what they want. Laid out
## as the agreed mockup (docs/mockups/edit-bay.html), in three columns:
## - left: the episode's title (three the AI drafted, or their own) and the cliffhanger (two or
##   three the night can answer, or their own, which plays but nudges nobody in), each a panel;
## - middle, Previously on…: the cut's three slots (what's ticked, in the order it plays), a strip
##   of the night with a dot for each scene (a click ticks it), filters by kind, then the scenes
##   (time, a tag for its kind, the faces of who it's about, its words; ticked rows lit). The
##   customers' posts and the viewers' comments (at closing) are scenes too;
## - right, On air: the title card as it'll air, a line on what the cut's made of, and, before the
##   night's opened, tonight's hours (영업시간: NightRules' limits, the bar's usual picked) and
##   booking a guest for it (섭외: ui/booking_panel.gd, rules/guests.gd).
## Nothing's running while it's open, so there's no timer. "Cut it" (Enter) airs it; Leave it to
## the writers leaves it (Esc is the game's menu, on every screen). What the PD used (filters, ticks from the strip or the list) is kept for the stats.

const Story = preload("res://scripts/rules/story.gd")
const Text = preload("res://scripts/rules/text.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Keepsakes = preload("res://scripts/rules/keepsakes.gd")
const Polaroid = preload("res://scripts/ui/polaroid.gd")
const BookingPanel = preload("res://scripts/ui/booking_panel.gd")

## The cut: {"title", "title_by", "cliffhanger" (if the PD chose one), "cliffhanger_by",
## "own_teaser", "hours" (tonight's, {"open", "close"}, if the PD changed them)}; {} leaves it
## all to the writers (and tonight's hours the bar's usual).
signal finished(cut: Dictionary)

const RED := Color("ff4f6d")  # the camera's red: the PD's
const EDGE := Color(1, 1, 1, 0.08)  # a panel's border
const LIT := Color("2c2a4c")  # a ticked scene's row
const CARD := Color("3a2c5e")  # the title card, as it'll air
const HEADING_HANGUL := "편집실"
## The screen's columns (x, width) and the panels' top and bottom.
const LEFT := Vector2(40, 500)
const MIDDLE := Vector2(570, 860)
const RIGHT := Vector2(1460, 420)
const TOP := 110.0
const BOTTOM := 958.0
const STRIP_WIDTH := 812.0

var _titles: Array = []  # {"hangul", "english"}: the writers' pick first
var _options: Array = []  # cliffhangers the night can answer: {"kind", "who", "teaser"}
var _writers_teaser := ""
var _title_picks: Array = []  # CheckBoxes: the titles, then "your own"
var _cliff_picks: Array = []  # CheckBoxes: the writers', the options, then "your own"
var _scenes: Array = []  # what "Previously on…" could be made of (Story.scene_options), in the order it happened
var _scene_ticks: Array = []  # CheckBoxes, one a scene
var _scene_rows: Array = []  # ...each one's row (PanelContainer), lit when ticked
var _strip_dots: Dictionary = {}  # scene k -> its dot on the night's strip (Button)
var tick_pins := true  # the PD's pins ticked to start with (false: the writers' cut went out at 3am, rules/pin_cut.gd)
var _ticked: Array = []  # ...the ticked ones, oldest tick first (a fourth drops the oldest)
var _first_ticks: Array = []  # ...as it opened (the pins): unchanged, nothing's rewritten
var _faces: Dictionary = {}
var _episode_tag := ""  # "S2 · EP 4"
var own_title: LineEdit
var own_teaser: LineEdit
var opens: OptionButton  # tonight's hours (null: the night's already open)
var closes: OptionButton
var _usual_hours := {}  # ...as they opened (the bar's usual)
var booking: BookingPanel  # booking a guest for tonight (null: the night's already open)
var problem: Label
var _done := false
# Previously on…'s parts, redrawn as the picks change.
var _count_note: Label
var _slots: Array = []  # the cut's three slots (PanelContainers)
var _filters: Dictionary = {}  # kind ("all", "pin", ...) -> its Button
var _showing := "all"
var _air_hangul: Label
var _air_english: Label
var _air_teaser: Label
var _made_of: Label
## Each kind of scene's tag (its words and colour), and the filters' order and words.
const TAGS := {"pin": ["PIN", RED], "moment": ["MOMENT", Ktv.MINT], "post": ["POST", Ktv.YELLOW], "comment": ["COMMENT", Ktv.PINK], "happened": ["NIGHT", Ktv.MUTED]}
const FILTERS := [["all", "All"], ["pin", "Pins"], ["moment", "Big moments"], ["post", "Posts"], ["comment", "Comments"]]
const FACE_SIZE := Vector2(40, 50)  # a portrait's 64 x 80, small, beside a scene
const SLOT_FACE := Vector2(32, 40)  # ...and in a slot of the cut
const FACES_MOST := 2  # faces beside one scene
var scenes_with_faces := 0  # for the stats and the log
## What the PD used, for the stats and the log: {"strip": ticks from the night's strip, "list":
## from the scene list}, and each filter used (kind -> clicks).
var ticks_from := {"strip": 0, "list": 0}
var filters_used := {}
var _tick_from := "list"  # where the tick being made came from ("": not counted, as tick_scene's)


func _init() -> void:
	name = "EditSuite"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # the suite's open: nothing behind it gets clicked
	z_index = 40


## Opens it on last night's episode: which it was ("season 1, episode 4": ShowSeasons.words), the drafted titles (the writers' first), the
## writers' teaser, the cliffhangers the night can answer, the scenes it could be made of, and
## the faces its diary entry kept (name -> {"key", "look"}); hours: the bar's usual, for tonight's
## hours ({}: the night's open already, so there are none to set); offer: who can be booked for
## tonight (visit.gd _booking_offer; {}: none, as the night's open).
func open(episode: String, titles: Array, writers_teaser: String, options: Array, scenes: Array = [], faces: Dictionary = {}, hours: Dictionary = {}, offer: Dictionary = {}) -> void:
	Ambience.screen("screen_tape", "the edit suite opening")  # (the tape deck, the reels going)
	_titles = titles.duplicate(true)
	_options = options.duplicate(true)
	_scenes = scenes.duplicate(true)
	_faces = faces
	_writers_teaser = writers_teaser
	_episode_tag = episode_tag(episode)
	var dim := ColorRect.new()
	dim.color = Color(Ktv.BACKGROUND, 0.98)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_add_heading(episode)
	_add_left()
	_add_middle()
	_add_right(hours, offer)
	_add_bottom()
	(_title_picks[0] as CheckBox).button_pressed = true
	(_cliff_picks[0] as CheckBox).button_pressed = true
	_refresh()


## "season 2, episode 4" as its tag, "S2 · EP 4" ("a pilot episode": "PILOT").
static func episode_tag(episode: String) -> String:
	var found := RegEx.create_from_string("season (\\d+), episode (\\d+)").search(episode.to_lower())
	if found == null:
		return "PILOT"
	return "S%s · EP %s" % [found.get_string(1), found.get_string(2)]


# --- Building it -----------------------------------------------------------------------------

func _add_heading(episode: String) -> void:
	var row := HBoxContainer.new()
	row.name = "EditHeading"
	row.position = Vector2(40, 30)
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var heading := Ktv.label("%s · THE EDIT SUITE" % HEADING_HANGUL, 40, Ktv.CREAM, 8)
	heading.name = "EditTitle"
	heading.mouse_filter = Control.MOUSE_FILTER_STOP
	heading.tooltip_text = Text.tip(Glossary.hangul_tip(HEADING_HANGUL))
	row.add_child(heading)
	var tag := _tag_label(_episode_tag, Ktv.PINK, 20)
	tag.name = "EpisodeTag"
	tag.mouse_filter = Control.MOUSE_FILTER_STOP
	tag.tooltip_text = Text.tip("Last night's episode: %s" % episode)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	var status := Ktv.label("●  PD AT THE DESK · NOTHING'S RUNNING", 17, RED)
	status.position = Vector2(1480, 50)
	status.size = Vector2(400, 30)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(status)


## Left: the title, then the cliffhanger, each its own panel.
func _add_left() -> void:
	var column := _column("EditLeft", LEFT)
	var title_box := _panel(column, "TitlePanel", false)
	title_box.add_child(_heading("THE TITLE"))
	for k in _titles.size():
		var title: Dictionary = _titles[k]
		var pick := _pick(Story.title_text(title), _title_picks, LEFT.y - 60)
		if str(title.get("hangul", "")) != "":
			pick.tooltip_text = Text.tip(Glossary.hangul_tip(str(title["hangul"])))
		if k == 0:
			title_box.add_child(_with_note(pick, "the writers' pick"))
		else:
			title_box.add_child(pick)
	own_title = _own("Your own title", Story.TITLE_MOST, _title_picks, title_box)
	column.add_child(_gap(10))
	var cliff_box := _panel(column, "CliffhangerPanel", false)
	cliff_box.add_child(_heading("THE CLIFFHANGER"))
	cliff_box.add_child(_with_note(_pick("«%s»" % _writers_teaser, _cliff_picks, LEFT.y - 60), "the writers'"))
	for option in _options:
		cliff_box.add_child(_pick("«%s»" % option["teaser"], _cliff_picks, LEFT.y - 60))
	own_teaser = _own("Your own teaser", Story.TEASER_MOST, _cliff_picks, cliff_box)
	cliff_box.add_child(_note("The game's cliffhangers bring their people in now and then, as TV does. Your own plays as the teaser, but can't bring anyone in.", LEFT.y - 46))


## Middle: Previously on…, the cut's slots, the night's strip, the filters and the scenes.
func _add_middle() -> void:
	var column := _column("EditMiddle", MIDDLE)
	var box := _panel(column, "PreviouslyPanel", true)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	top.add_child(_heading("PREVIOUSLY ON…"))
	_count_note = Ktv.label("", 17, Ktv.MUTED)
	_count_note.name = "CutCount"
	_count_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_count_note)
	var slots := HBoxContainer.new()
	slots.name = "CutSlots"
	slots.add_theme_constant_override("separation", 12)
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(slots)
	for k in Story.MAX_SCENES:
		var slot := PanelContainer.new()
		slot.name = "CutSlot%d" % k
		slot.custom_minimum_size = Vector2((MIDDLE.y - 44 - 24) / Story.MAX_SCENES, 86)
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slots.add_child(slot)
		_slots.append(slot)
	if _scenes.is_empty():
		box.add_child(_note("Nothing from last night to choose from: the writers make it of what there is.", MIDDLE.y - 44))
		return
	box.add_child(_strip())
	box.add_child(_filter_row())
	var scroll := ScrollContainer.new()  # (a busy night's list scrolls inside its panel)
	scroll.name = "SceneScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "SceneList"
	list.custom_minimum_size = Vector2(MIDDLE.y - 60, 0)
	list.add_theme_constant_override("separation", 4)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(list)
	for k in _scenes.size():
		list.add_child(_scene_row(k))
	_first_ticks = _ticked.duplicate()


## One scene in the list: its tick, the time, a tag for its kind, the faces, its words. A click
## anywhere on the row ticks it.
func _scene_row(k: int) -> PanelContainer:
	var scene: Dictionary = _scenes[k]
	var lit := PanelContainer.new()
	lit.name = "SceneLit%d" % k
	lit.mouse_filter = Control.MOUSE_FILTER_STOP
	lit.gui_input.connect(_on_row_input.bind(k))
	var row := HBoxContainer.new()
	row.name = "SceneRow%d" % k
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	lit.add_child(row)
	var tick := CheckBox.new()
	tick.name = "Scene%d" % k
	tick.pressed.connect(func(): Ambience.screen("screen_tape", "the edit suite: a scene ticked"))
	tick.focus_mode = Control.FOCUS_NONE
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Ktv.light_ticks(tick)
	var korean := Glossary.hangul_tips(str(scene["text"]))  # (a post's app, a comment's place, Korean in their words)
	if korean != "":
		tick.tooltip_text = Text.tip(korean)
	if tick_pins and str(scene["kind"]) == "pin" and _ticked.size() < Story.MAX_SCENES:
		tick.button_pressed = true
		_ticked.append(k)
	tick.toggled.connect(_on_scene_ticked.bind(k))
	_scene_ticks.append(tick)
	_scene_rows.append(lit)
	row.add_child(tick)
	var time := Ktv.label(_when(scene), 17, Ktv.MUTED)
	time.name = "SceneTime%d" % k
	time.custom_minimum_size = Vector2(76, 0)
	time.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(time)
	var tag := _tag_label(TAGS.get(str(scene["kind"]), TAGS["happened"])[0], TAGS.get(str(scene["kind"]), TAGS["happened"])[1], 13)
	tag.name = "SceneTag%d" % k
	tag.custom_minimum_size = Vector2(84, 0)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	if _add_faces(row, scene, FACE_SIZE) > 0:
		scenes_with_faces += 1
	var words := Ktv.label(Text.shorten(str(scene["text"]), 150), 18, Ktv.LIGHT)
	words.name = "SceneWords%d" % k
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.custom_minimum_size = Vector2(300, 0)
	if korean != "":
		words.mouse_filter = Control.MOUSE_FILTER_PASS  # (its Korean on hover; a click still ticks the row)
		words.tooltip_text = Text.tip(korean)
	row.add_child(words)
	return lit


## The night from opening to closing, a dot for each scene with a time (a comment at closing);
## pins red, moments mint, posts yellow. A click on a dot ticks its scene.
func _strip() -> Control:
	var span := _strip_span()
	var strip := Control.new()
	strip.name = "NightStrip"
	strip.custom_minimum_size = Vector2(STRIP_WIDTH, 52)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := ColorRect.new()
	line.color = Color(Ktv.MUTED, 0.45)
	line.position = Vector2(0, 13)
	line.size = Vector2(STRIP_WIDTH, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(line)
	var marks := [[span.x, NightRules.hour_text(int(span.x)).to_upper(), HORIZONTAL_ALIGNMENT_LEFT], [span.y, NightRules.hour_text(int(span.y)).to_upper(), HORIZONTAL_ALIGNMENT_RIGHT]]
	if span.x < 24 * 60 and span.y > 24 * 60:
		marks.append([24 * 60, "MIDNIGHT", HORIZONTAL_ALIGNMENT_CENTER])
	for mark in marks:
		var label := Ktv.label(str(mark[1]), 13, Ktv.MUTED)
		var x := _strip_x(float(mark[0]), span)
		label.size = Vector2(120, 18)
		label.horizontal_alignment = mark[2]
		label.position = Vector2({HORIZONTAL_ALIGNMENT_LEFT: x, HORIZONTAL_ALIGNMENT_RIGHT: x - 120, HORIZONTAL_ALIGNMENT_CENTER: x - 60}[mark[2]], 28)
		strip.add_child(label)
	for k in _scenes.size():
		var at := _strip_at(_scenes[k], span)
		if at < 0:
			continue
		var dot := Button.new()
		dot.name = "StripDot%d" % k
		dot.focus_mode = Control.FOCUS_NONE
		dot.set_meta("centre", Vector2(_strip_x(at, span), 14))
		dot.tooltip_text = Text.tip("%s · %s" % [_when(_scenes[k]), Text.shorten(str(_scenes[k]["text"]), 90)])
		dot.pressed.connect(_on_dot_pressed.bind(k))
		strip.add_child(dot)
		_strip_dots[k] = dot
	return strip


## The strip's first and last minutes: the usual 6pm to 3am, widened to the hour for any scene outside it.
func _strip_span() -> Vector2:
	var first := NightRules.OPEN_MINUTES
	var last := NightRules.CLOSE_MINUTES
	for scene in _scenes:
		var at := int(scene["at"])
		if at >= 0:
			@warning_ignore("integer_division")
			first = mini(first, at / 60 * 60)
			@warning_ignore("integer_division")
			last = maxi(last, (at + 59) / 60 * 60)
	return Vector2(first, last)


## Where a scene goes on the strip (game minutes), or -1 if it has no time: a comment's at closing.
func _strip_at(scene: Dictionary, span: Vector2) -> float:
	if int(scene["at"]) >= 0:
		return float(scene["at"])
	return span.y if str(scene.get("kind", "")) == "comment" else -1.0


func _strip_x(at: float, span: Vector2) -> float:
	return clampf((at - span.x) / maxf(1.0, span.y - span.x), 0.0, 1.0) * (STRIP_WIDTH - 24) + 12


## Show: all, or one kind, with how many there are of each.
func _filter_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "SceneFilters"
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var show_label := Ktv.label("Show:", 17, Ktv.MUTED)
	show_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(show_label)
	var group := ButtonGroup.new()
	for pair in FILTERS:
		var kind := str(pair[0])
		var count := _scenes.size() if kind == "all" else _scenes.filter(func(s): return str(s["kind"]) == kind).size()
		var button := Button.new()
		button.name = "Filter_%s" % kind
		button.text = "%s %d" % [pair[1], count]
		button.toggle_mode = true
		button.button_group = group
		button.focus_mode = Control.FOCUS_NONE
		button.disabled = count == 0
		button.button_pressed = kind == "all"
		button.add_theme_font_size_override("font_size", 16)
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var style := Ktv.pill(Color(0, 0, 0, 0), 14, 1, 12, false)
			style.border_color = RED if state.contains("pressed") else Color(Ktv.MUTED, 0.5 if state != "disabled" else 0.2)
			style.content_margin_top = 3
			style.content_margin_bottom = 3
			button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_color", Ktv.LIGHT)
		button.add_theme_color_override("font_pressed_color", Ktv.CREAM)
		button.add_theme_color_override("font_hover_pressed_color", Ktv.CREAM)
		button.add_theme_color_override("font_disabled_color", Color(Ktv.MUTED, 0.4))
		button.pressed.connect(show_only.bind(kind, true))
		row.add_child(button)
		_filters[kind] = button
	return row


## Right: On air (the title card as it'll air, and what the cut's made of), tonight's hours
## before the night's opened, and booking a guest for it.
func _add_right(hours: Dictionary, offer: Dictionary = {}) -> void:
	var column := _column("EditRight", RIGHT)
	var box := _panel(column, "OnAirPanel", false)
	box.add_child(_heading("ON AIR · THE CUT"))
	var card := PanelContainer.new()
	card.name = "TitleCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = CARD
	style.set_corner_radius_all(4)
	style.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", style)
	box.add_child(card)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 6)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(lines)
	var ep := _tag_label(_episode_tag.replace("· EP", "· EP.") if _episode_tag != "PILOT" else "PILOT", Ktv.PINK, 14)
	ep.name = "OnAirEpisode"
	ep.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lines.add_child(ep)
	_air_hangul = Ktv.label("", 32, Ktv.CREAM, 4)
	_air_hangul.name = "OnAirHangul"
	_air_hangul.mouse_filter = Control.MOUSE_FILTER_STOP
	lines.add_child(_air_hangul)
	_air_english = Ktv.label("", 21, Ktv.LIGHT)
	_air_english.name = "OnAirTitle"
	_air_english.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_air_english.custom_minimum_size = Vector2(RIGHT.y - 80, 0)
	lines.add_child(_air_english)
	_air_teaser = Ktv.label("", 17, Ktv.YELLOW)
	_air_teaser.name = "OnAirTeaser"
	_air_teaser.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_air_teaser.custom_minimum_size = Vector2(RIGHT.y - 80, 0)
	lines.add_child(_air_teaser)
	_made_of = _note("", RIGHT.y - 46)
	_made_of.name = "CutMadeOf"
	box.add_child(_made_of)
	if not hours.is_empty():
		column.add_child(_gap(10))
		_add_hours(_panel(column, "HoursPanel", false), hours)
	if not offer.is_empty():
		booking = BookingPanel.new()
		_panel(column, "BookingBox", false).add_child(booking)
		booking.build(offer, RIGHT.y - 46)
		booking.menu.item_selected.connect(func(_k): Ambience.screen("screen_tape", "the edit suite: booking a guest"))
		for typed in [booking.own_name, booking.own_famous]:
			(typed as LineEdit).text_submitted.connect(func(_text): cut())  # (Enter in a box: Cut it, as the title's and the teaser's)


## Tonight's hours (영업시간): when it opens (5pm to 9pm) and closes (midnight to 5am), on the hour,
## the bar's usual picked. Checked as it's cut (NightRules.hours_problem).
func _add_hours(box: VBoxContainer, hours: Dictionary) -> void:
	_usual_hours = hours.duplicate()
	var heading := _heading("TONIGHT'S HOURS · 영업시간")
	heading.name = "HoursHeading"
	heading.mouse_filter = Control.MOUSE_FILTER_STOP
	heading.tooltip_text = Text.tip(Glossary.hangul_tip("영업시간"))
	box.add_child(heading)
	var row := HBoxContainer.new()
	row.name = "HoursRow"
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	row.add_child(Ktv.label("Opens", 19, Ktv.CREAM))
	opens = _hour_choice("HoursOpen", NightRules.EARLIEST_OPEN, NightRules.LATEST_OPEN, int(hours["open"]))
	row.add_child(opens)
	row.add_child(Ktv.label("  Closes", 19, Ktv.CREAM))
	closes = _hour_choice("HoursClose", NightRules.EARLIEST_CLOSE, NightRules.LATEST_CLOSE, int(hours["close"]))
	row.add_child(closes)
	box.add_child(_note("The bar's usual: %s. Tonight only, and at least %d hours; only before the night's opened. A later start skips the quiet evening; an earlier close loses the stragglers." % [NightRules.hours_text(hours), roundi(NightRules.SHORTEST_NIGHT / 60.0)], RIGHT.y - 46))


## Along the bottom: a line, what's going on, then Leave it to the writers and Cut it.
func _add_bottom() -> void:
	var line := ColorRect.new()
	line.color = EDGE
	line.position = Vector2(40, 980)
	line.size = Vector2(1840, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	var says := VBoxContainer.new()
	says.position = Vector2(40, 996)
	says.size = Vector2(1100, 70)
	says.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(says)
	says.add_child(Ktv.label("The writers' cut is picked: change what you like. Nothing's running while you're in here.", 18, Ktv.MUTED))
	problem = Ktv.label("", 18, RED)
	problem.name = "EditProblem"
	says.add_child(problem)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 24)
	buttons.position = Vector2(1180, 998)
	buttons.size = Vector2(700, 52)
	add_child(buttons)
	var leave := _button("WritersHaveIt", "Leave it to the writers", leave_it)
	var plain := Ktv.pill(Color(0, 0, 0, 0), 4, 1, 22, false)
	plain.border_color = Color(Ktv.MUTED, 0.6)
	leave.add_theme_stylebox_override("normal", plain)
	buttons.add_child(leave)
	var cut_it := _button("CutIt", "Cut it  (Enter)", cut)
	var red := Ktv.pill(RED, 4, 0, 30, false)
	cut_it.add_theme_stylebox_override("normal", red)
	var hover := Ktv.pill(RED.lightened(0.15), 4, 0, 30, false)
	cut_it.add_theme_stylebox_override("hover", hover)
	cut_it.add_theme_stylebox_override("pressed", hover)
	cut_it.add_theme_color_override("font_color", Ktv.INK)
	cut_it.add_theme_color_override("font_hover_color", Ktv.INK)
	cut_it.add_theme_color_override("font_pressed_color", Ktv.INK)
	buttons.add_child(cut_it)


## A choice of hours from first to last (game minutes), on the hour, with this one picked.
func _hour_choice(choice_name: String, first: int, last: int, picked: int) -> OptionButton:
	var choice := OptionButton.new()
	choice.name = choice_name
	choice.focus_mode = Control.FOCUS_NONE
	choice.add_theme_font_size_override("font_size", 19)
	for at in range(first, last + 1, 60):
		choice.add_item(NightRules.hour_text(at), at)
		if at == picked:
			choice.select(choice.item_count - 1)
	choice.item_selected.connect(func(_k): Ambience.screen("screen_tape", "the edit suite: tonight's hours"))
	return choice


## Picks tonight's hours (game minutes), as the PD would.
func pick_hours(open_at: int, close_at: int) -> void:
	for pair in [[opens, open_at], [closes, close_at]]:
		var choice: OptionButton = pair[0]
		var k := choice.get_item_index(int(pair[1]))
		if k >= 0:
			choice.select(k)


## The faces of who a scene's about (up to FACES_MOST), small, before it: a moment's or a post's
## in its mood, anyone else calm; their name on hover. How many it got.
func _add_faces(row: HBoxContainer, scene: Dictionary, face_size: Vector2) -> int:
	var shown := 0
	var mood := str(scene.get("mood", "calm")) if ["moment", "post"].has(str(scene.get("kind", ""))) else "calm"
	for person in scene.get("who", []):
		if shown >= FACES_MOST:
			break
		var face := Keepsakes.face(_faces, str(person), mood)
		var picture := Polaroid.picture_of(face) if not face.is_empty() else null
		if picture == null:
			continue
		var rect := TextureRect.new()
		rect.name = "SceneFace"
		rect.texture = picture
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.custom_minimum_size = face_size
		rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rect.mouse_filter = Control.MOUSE_FILTER_PASS
		rect.tooltip_text = Text.tip(str(face["name"]))
		rect.set_meta("who", str(face["name"]))
		row.add_child(rect)
		shown += 1
	if not _faces.is_empty() and shown < FACES_MOST and face_size == FACE_SIZE:  # (the scenes still line up, faces or not)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2((FACES_MOST - shown) * (face_size.x + 10) - 10, 0)
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(gap)
	return shown


# --- The pieces ------------------------------------------------------------------------------

## A column of the screen (x, width), from the top to the bottom of the panels.
func _column(column_name: String, across: Vector2) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = column_name
	column.position = Vector2(across.x, TOP)
	column.size = Vector2(across.y, BOTTOM - TOP)
	column.add_theme_constant_override("separation", 12)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	return column


## A panel in a column (filling the rest of it if asked); returns the box its contents go in.
func _panel(column: VBoxContainer, panel_name: String, fill: bool) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = panel_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Ktv.PANEL
	style.border_color = EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	if fill:
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	return box


func _gap(height: float) -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, height)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return gap


## A small tag: words on a colour (a scene's kind, the episode).
func _tag_label(words: String, colour: Color, font_size: int) -> Label:
	var tag := Ktv.label(words, font_size, Ktv.INK)
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(3)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	tag.add_theme_stylebox_override("normal", style)
	return tag


func _heading(text: String) -> Label:
	return Ktv.label(text, 24, Ktv.ORANGE)


func _note(text: String, width: float) -> Label:
	var label := Ktv.label(text, 17, Ktv.MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(width, 0)
	return label


## A pick with a small note after it ("the writers' pick").
func _with_note(pick: CheckBox, words: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if pick.text.length() <= 34:  # (short: the note right after it; long, it wraps and the note sits at the end)
		pick.custom_minimum_size.x = 0
		pick.autowrap_mode = TextServer.AUTOWRAP_OFF
	else:
		pick.custom_minimum_size.x -= 120
	row.add_child(pick)
	var note := Ktv.label(words, 14, Ktv.MUTED)
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(note)
	return row


## A choice in a group (only one ticked at a time).
func _pick(text: String, group: Array, width: float) -> CheckBox:
	var pick := CheckBox.new()
	pick.text = text
	pick.focus_mode = Control.FOCUS_NONE
	pick.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pick.custom_minimum_size = Vector2(width, 0)
	pick.add_theme_font_size_override("font_size", 19)
	pick.add_theme_color_override("font_color", Ktv.LIGHT)
	pick.add_theme_color_override("font_pressed_color", Ktv.CREAM)
	pick.add_theme_color_override("checkbox_unchecked_color", Ktv.MUTED)  # (the empty circle, visible on the dark)
	pick.add_theme_color_override("checkbox_checked_color", RED)
	if group.is_empty():
		pick.button_group = ButtonGroup.new()
	else:
		pick.button_group = (group[0] as CheckBox).button_group
	pick.name = "Pick%d" % group.size()
	pick.pressed.connect(func(): Ambience.screen("screen_tape", "the edit suite: a pick"))  # (the tape deck's key)
	pick.toggled.connect(func(_on): _refresh())
	group.append(pick)
	return pick


## "Your own": a choice with a box to write in (typing ticks it).
func _own(label: String, most: int, group: Array, box: VBoxContainer) -> LineEdit:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var pick := _pick("", group, 0)
	pick.autowrap_mode = TextServer.AUTOWRAP_OFF
	pick.tooltip_text = Text.tip(label)
	row.add_child(pick)
	var typed := LineEdit.new()
	typed.name = label.replace(" ", "")
	typed.placeholder_text = label
	typed.max_length = most
	typed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	typed.add_theme_font_size_override("font_size", 18)
	typed.text_changed.connect(func(_text):
		pick.button_pressed = true
		_refresh())
	typed.text_submitted.connect(func(_text): cut())
	row.add_child(typed)
	box.add_child(row)
	return typed


func _button(button_name: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 48)
	button.add_theme_font_size_override("font_size", 21)
	button.pressed.connect(action)
	return button


## A scene's time: "10:30pm", or a comment's closing, or "all night".
func _when(scene: Dictionary) -> String:
	return NightRules.clock_text(int(scene["at"])) if int(scene["at"]) >= 0 else str(scene.get("when", "all night"))


# --- Redrawing as the picks change ---------------------------------------------------------

## The slots, the strip's dots, the lit rows, the title card and what the cut's made of, as picked now.
func _refresh() -> void:
	if _air_english == null or _slots.is_empty():
		return
	var order := _ticked.duplicate()
	order.sort()
	_count_note.text = ("%d of %d · they play in the order they happened" % [order.size(), Story.MAX_SCENES]) if not order.is_empty() else "nothing ticked: the writers choose"
	for k in _slots.size():
		_fill_slot(_slots[k], k, int(order[k]) if k < order.size() else -1)
	for k in _scene_rows.size():
		var style := StyleBoxFlat.new()
		style.bg_color = LIT if _ticked.has(k) else Color(0, 0, 0, 0)
		style.set_corner_radius_all(3)
		style.set_content_margin_all(8)
		(_scene_rows[k] as PanelContainer).add_theme_stylebox_override("panel", style)
	for k in _strip_dots:
		var on := _ticked.has(k)
		var colour: Color = TAGS.get(str(_scenes[k]["kind"]), TAGS["happened"])[1]
		var button := _strip_dots[k] as Button
		var side := 20.0 if on else 12.0  # (a ticked scene's dot bigger, ringed)
		var centre: Vector2 = button.get_meta("centre")
		button.custom_minimum_size = Vector2(side, side)
		button.size = Vector2(side, side)
		button.position = centre - Vector2(side, side) / 2.0
		for state in ["normal", "hover", "pressed"]:
			var dot := StyleBoxFlat.new()
			dot.bg_color = colour if state != "hover" else colour.lightened(0.25)
			dot.set_corner_radius_all(10)
			if on:
				dot.border_color = Ktv.CREAM
				dot.set_border_width_all(2)
			button.add_theme_stylebox_override(state, dot)
	var title := _airing_title()
	_air_hangul.text = str(title.get("hangul", ""))
	_air_hangul.visible = _air_hangul.text != ""
	_air_hangul.tooltip_text = Text.tip(Glossary.hangul_tips(_air_hangul.text)) if _air_hangul.visible else ""
	_air_english.text = str(title.get("english", ""))
	_air_teaser.text = "«%s»" % _airing_teaser()
	var scenes_words := "the writers choose the scenes"
	if not order.is_empty():
		var first := _first_ticks.duplicate()
		first.sort()
		scenes_words = "%d scene%s, %s" % [order.size(), "" if order.size() == 1 else "s", "all your pins" if order == first else "your pick"]
	var t := _picked(_title_picks)
	var c := _picked(_cliff_picks)
	var by := ("the writers' title and cliffhanger" if c == 0 else "the writers' title, your cliffhanger") if t == 0 else ("your title, the writers' cliffhanger" if c == 0 else "your title and cliffhanger")
	_made_of.text = "Previously on… %s · %s" % [scenes_words, by]


## One of the cut's slots: which it plays, its time, the faces, the words; or empty.
func _fill_slot(slot: PanelContainer, k: int, scene_k: int) -> void:
	for child in slot.get_children():
		slot.remove_child(child)
		child.queue_free()
	var style := StyleBoxFlat.new()
	style.bg_color = Ktv.BACKGROUND if scene_k >= 0 else Color(0, 0, 0, 0)
	style.border_color = RED if scene_k >= 0 else Color(Ktv.MUTED, 0.3)
	style.set_border_width_all(2 if scene_k >= 0 else 1)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(10)
	slot.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(box)
	if scene_k < 0:
		box.add_child(Ktv.label("%d · empty" % (k + 1), 13, Color(Ktv.MUTED, 0.6)))
		return
	var scene: Dictionary = _scenes[scene_k]
	box.add_child(Ktv.label("%d · %s" % [k + 1, _when(scene).to_upper()], 13, RED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	_add_faces(row, scene, SLOT_FACE)
	var words := Ktv.label(Text.shorten(_slot_words(scene), 64), 15, Ktv.LIGHT)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.custom_minimum_size = Vector2(120, 0)
	row.add_child(words)


## A scene in a few words for its slot: a pin's line, a moment's caption, a post's or comment's words.
func _slot_words(scene: Dictionary) -> String:
	match str(scene.get("kind", "")):
		"pin":
			return "%s: \"%s\"" % [scene["quote"]["speaker"], scene["quote"]["text"]]
		"moment":
			return "%s: %s" % [", ".join(PackedStringArray(scene.get("who", []))), scene.get("caption", "")]
		"post":
			return "\"%s\"" % str(scene.get("post", {}).get("text", scene["text"]))
		"comment":
			return "\"%s\"" % str(scene.get("comment", {}).get("text", scene["text"]))
	return str(scene["text"])


## The title as it'll air now: the picked one, or what's typed.
func _airing_title() -> Dictionary:
	var t := _picked(_title_picks)
	if t == _titles.size():
		return {"hangul": "", "english": own_title.text if own_title.text.strip_edges() != "" else "(your own title)"}
	return _titles[t] if t < _titles.size() else {}


func _airing_teaser() -> String:
	var c := _picked(_cliff_picks)
	if c == 0:
		return _writers_teaser
	if c == _options.size() + 1:
		return own_teaser.text if own_teaser.text.strip_edges() != "" else "(your own teaser)"
	return str(_options[c - 1]["teaser"])


# --- What the PD does ------------------------------------------------------------------------

## A scene ticked or unticked: three at most, a fourth dropping the oldest tick.
func _on_scene_ticked(on: bool, k: int) -> void:
	if _tick_from != "":
		ticks_from[_tick_from] = int(ticks_from.get(_tick_from, 0)) + 1
	_tick_from = "list"
	_ticked.erase(k)
	if on:
		_ticked.append(k)
		if _ticked.size() > Story.MAX_SCENES:
			var oldest: int = _ticked.pop_front()
			(_scene_ticks[oldest] as CheckBox).set_pressed_no_signal(false)
	_refresh()


## A click on a scene's row (not its tick box): ticks or unticks it, as the box would.
func _on_row_input(event: InputEvent, k: int) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	Ambience.screen("screen_tape", "the edit suite: a scene ticked")
	_tick_from = "list"
	var tick := _scene_ticks[k] as CheckBox
	tick.button_pressed = not tick.button_pressed
	accept_event()


## A dot on the night's strip clicked: its scene ticked (or unticked).
func _on_dot_pressed(k: int) -> void:
	Ambience.screen("screen_tape", "the edit suite: a scene ticked")
	_tick_from = "strip"
	var tick := _scene_ticks[k] as CheckBox
	tick.button_pressed = not tick.button_pressed
	_tick_from = "list"


## Ticks (or unticks) scene k, as a click would; from: "strip" or "list" to count it as the
## PD's click there ("": not counted).
func tick_scene(k: int, on: bool = true, from: String = "") -> void:
	var tick := _scene_ticks[k] as CheckBox
	if tick.button_pressed == on:
		return
	_tick_from = from
	tick.button_pressed = on
	_tick_from = "list"


## Shows only one kind of scene in the list ("all": every one); counted if it's the PD's. Whether
## it could (false: no scenes of that kind).
func show_only(kind: String, counted: bool = true) -> bool:
	if not _filters.has(kind) or (_filters[kind] as Button).disabled:
		return false
	_showing = kind
	(_filters[kind] as Button).set_pressed_no_signal(true)
	if counted:
		filters_used[kind] = int(filters_used.get(kind, 0)) + 1
		Ambience.screen("screen_tape", "the edit suite: a filter")
	for k in _scene_rows.size():
		(_scene_rows[k] as Control).visible = kind == "all" or str(_scenes[k]["kind"]) == kind
	return true


## Which kinds of scene are shown now.
func showing() -> String:
	return _showing


## What the PD used, for the stats and the log: {"strip", "list", "filters": {kind: clicks}}.
func used() -> Dictionary:
	return {"strip": int(ticks_from["strip"]), "list": int(ticks_from["list"]), "filters": filters_used.duplicate()}


## The scenes ticked now, in the order they happened.
func ticked_scenes() -> Array:
	var order := _ticked.duplicate()
	order.sort()
	return order.map(func(k): return _scenes[k])


## Ticks title k (the last: your own) or cliffhanger k (0: the writers'; the last: your own).
func pick_title(k: int) -> void:
	(_title_picks[k] as CheckBox).button_pressed = true


func pick_cliffhanger(k: int) -> void:
	(_cliff_picks[k] as CheckBox).button_pressed = true


func _picked(group: Array) -> int:
	for k in group.size():
		if (group[k] as CheckBox).button_pressed:
			return k
	return 0


## "Cut it": checks what was written, then sends the cut out.
func cut() -> void:
	if _done:
		return
	var chosen := {"title_by": "writers", "cliffhanger_by": "writers", "own_teaser": false}
	var t := _picked(_title_picks)
	if t == _titles.size():  # (your own)
		var checked := Story.check_typed(own_title.text, Story.TITLE_MOST, false)
		if str(checked["problem"]) != "":
			problem.text = "The title: " + str(checked["problem"])
			return
		chosen["title"] = {"hangul": "", "english": str(checked["text"])}
		chosen["title_by"] = "pd"
	else:
		chosen["title"] = _titles[t]
		chosen["title_by"] = "writers" if t == 0 else "pd"
	var now := _ticked.duplicate()
	now.sort()
	var first := _first_ticks.duplicate()
	first.sort()
	if not now.is_empty() and now != first:  # (changed, and not to nothing: the PD's scenes, so it's rewritten)
		chosen["scenes"] = ticked_scenes()
		chosen["scenes_by"] = "pd"
	var c := _picked(_cliff_picks)
	if c == _options.size() + 1:  # (your own)
		var checked := Story.check_typed(own_teaser.text, Story.TEASER_MOST, true)
		if str(checked["problem"]) != "":
			problem.text = "The teaser: " + str(checked["problem"])
			return
		chosen["cliffhanger"] = {"kind": "other", "who": [], "teaser": str(checked["text"])}
		chosen["cliffhanger_by"] = "pd"
		chosen["own_teaser"] = true
	elif c > 0:
		chosen["cliffhanger"] = _options[c - 1]
		chosen["cliffhanger_by"] = "pd"
	if opens != null:
		var tonight := {"open": opens.get_selected_id(), "close": closes.get_selected_id()}
		var wrong := NightRules.hours_problem(int(tonight["open"]), int(tonight["close"]))
		if wrong != "":
			problem.text = "Tonight's hours: " + wrong
			return
		if int(tonight["open"]) != int(_usual_hours["open"]) or int(tonight["close"]) != int(_usual_hours["close"]):
			chosen["hours"] = tonight
	if booking != null:
		var booked := booking.value()
		if str(booked["problem"]) != "":
			problem.text = str(booked["problem"])
			return
		if not (booked["booking"] as Dictionary).is_empty():
			chosen["booking"] = booked["booking"]
	_finish(chosen)


## Leave it to the writers: their cut, as if the PD had never stepped in.
func leave_it() -> void:
	if not _done:
		_finish({})


func _finish(chosen: Dictionary) -> void:
	Ambience.screen("screen_tape", "the edit suite: %s" % ("the cut sent out" if not chosen.is_empty() else "the writers' cut"))
	_done = true
	finished.emit(chosen)
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
		cut()  # (Esc is the menu's, on every screen: ui/game_menu.gd; Leave it to the writers is its button)
		get_viewport().set_input_as_handled()
