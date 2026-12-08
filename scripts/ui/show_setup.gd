extends Control
## The production meeting (방송 준비): while a new bar's being made, the PD can step in (from the
## loading screen, or Enter) and set the show up before its first episode. Full screen, the game's
## defaults picked, so the PD only changes what they want. Laid out as the agreed mockup
## (docs/mockups/production-meeting.html): where the show starts, as a ladder of three panels
## (rules/ladder.gd: a new bar's starts on the phone stream; starting higher skips the climb,
## mostly for trying the rungs out); the owner's casting photos below (faces of their own:
## visit.gd _cast_owner_face shows them here as they come, show_casting; the game's pick framed in
## the camera's red, the PD can choose another or have three more taken); beside them more of the
## show's setup (rules/setup_choices.gd): behind the camera (the niece or nephew), the season's
## length, the content setting (rules/content_setting.gd), and the owner's kind and the bar's
## look, each the game's own pick to start with; the call sheet on the right, the show at a
## glance as it'll start, each choice's row changing with it; and under it, booking a guest for
## the first night (ui/booking_panel.gd: a new bar has no regulars yet, so only a star).
## Nothing's running while it's open, and the bar waits for it. "Start the show" (Enter) closes
## it with what's picked (Esc is the game's menu, on every screen).
## Opened again at 3am after a finale for the next season (open's season): then only the season's
## length and the content setting can change; the rest belong to the bar, shown locked.

const Ladder = preload("res://scripts/rules/ladder.gd")
const HoverCard = preload("res://scripts/ui/hover_card.gd")
const Text = preload("res://scripts/rules/text.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const SetupChoices = preload("res://scripts/rules/setup_choices.gd")
const ContentSetting = preload("res://scripts/rules/content_setting.gd")
const BookingPanel = preload("res://scripts/ui/booking_panel.gd")

## What's chosen: the setup (SetupChoices: {"rung", "relation", "episodes", "content", "owner", "look"}).
signal finished(choices: Dictionary)
## The PD picks the owner's face: this round's casting photo k.
signal face_picked(k: int)
## The PD wants three more casting photos.
signal reshoot_wanted

const RED := Color("ff4f6d")  # the camera's red: the PD's
const EDGE := Color(1, 1, 1, 0.08)  # a panel's border
const HEADING_HANGUL := "방송 준비"
const LADDER_RECT := Rect2(40, 110, 1350, 300)
const CASTING_RECT := Rect2(40, 432, 620, 526)
const SHEET_RECT := Rect2(1420, 110, 460, 548)
const BOOKING_RECT := Rect2(1420, 670, 460, 288)  # under the call sheet: booking a guest for the first night (섭외)
const MORE_RECT := Rect2(680, 432, 710, 526)  # beside the casting photos: more of the show's setup
const SMALL_HEIGHT := 210.0  # the top row's three panels (behind the camera, the season, the content setting)
const RUNG_WIDTH := 410.0

var _rung_picks: Array = []  # CheckBoxes, one a rung, lowest first
var _rung_panels: Array = []  # ...each one's panel, framed red when picked
var _done := false
var _casting_note: Label
var _casting_row: HBoxContainer
var _reshoot: Button
var _regulars_note: Label
var _sheet: Dictionary = {}  # the call sheet's values: "bar", "owner", "starts", "season", "camera", "content", "kind", "look", "casting", "regulars" -> Label
var _season := 0  # 0: a new bar's meeting; otherwise the season it's setting up (the rest locked)
var _start_with := {}  # the setup it opened with (SetupChoices.tidy)
var _picks := {}  # each choice's radio buttons: "relation", "episodes", "content" -> [[value, CheckBox]...]
var _menus := {}  # the owner's and the bar's look's: "gender", "age", "type", "sign", "shape", "tarp", "touch" -> [OptionButton, [values]]
var _start: Button
var booking: BookingPanel  # booking a guest for the first night (null between seasons)
var _problem: Label  # what's wrong with a written-in star, along the bottom
const PHOTO_SCALE := 2  # the casting photos: the portrait's pixels two to one, never smoothed


func _init() -> void:
	name = "ShowSetup"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # it's open: nothing behind it gets clicked
	z_index = 40


## Opens it with what's chosen so far (the game's defaults to start with: SetupChoices.defaults).
## season: 0 for a new bar's; the next season's number at 3am after a finale (only its length and
## the content setting can change then).
## offer: who can be booked for the first night (visit.gd _booking_offer; {} between seasons).
func open(start_with: Dictionary = {}, season: int = 0, offer: Dictionary = {}) -> void:
	_season = season
	_start_with = SetupChoices.tidy(start_with)
	var dim := ColorRect.new()
	dim.color = Color(Ktv.BACKGROUND, 0.98)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_add_heading()
	_add_ladder(str(_start_with["rung"]))
	_add_casting()
	_add_more()
	_add_call_sheet()
	_add_booking(offer)
	_add_bottom()
	_refresh()


# --- Building it -----------------------------------------------------------------------------

func _add_heading() -> void:
	var row := HBoxContainer.new()
	row.position = Vector2(40, 30)
	row.add_theme_constant_override("separation", 22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	var heading := Ktv.label("%s · SETTING UP THE SHOW" % HEADING_HANGUL, 40, Ktv.CREAM, 8)
	heading.name = "SetupHeading"
	heading.mouse_filter = Control.MOUSE_FILTER_STOP
	heading.tooltip_text = Text.tip(Glossary.hangul_tip(HEADING_HANGUL))
	row.add_child(heading)
	var tag := Ktv.label("BEFORE EP 1" if _season == 0 else "BEFORE S%d · EP 1" % _season, 20, Ktv.INK)
	tag.name = "SetupTag"
	tag.add_theme_stylebox_override("normal", _tag_style(Ktv.PINK))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	var status := Ktv.label("●  THE PRODUCTION MEETING · THE TENT'S GOING UP" if _season == 0 else "●  THE PRODUCTION MEETING · BETWEEN SEASONS", 17, RED)
	status.position = Vector2(1280, 50)
	status.size = Vector2(600, 30)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(status)


## Where the show starts: the three rungs side by side, lowest first, each a panel (its name,
## its word and units, what it means; the game's pick marked).
func _add_ladder(chosen: String) -> void:
	var box := _panel("LadderPanel", LADDER_RECT)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	top.add_child(_heading("WHERE THE SHOW STARTS"))
	var about := Ktv.label("A new show starts on the phone and climbs season by season. Starting higher skips the climb." if _season == 0 else
		"Where the show is now: the channel's verdict on the last season decided it.", 16, Ktv.MUTED)
	about.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(about)
	var rungs := HBoxContainer.new()
	rungs.name = "Ladder"
	rungs.add_theme_constant_override("separation", 10)
	rungs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rungs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(rungs)
	for rung in Ladder.RUNGS:
		if not _rung_picks.is_empty():
			var step := Ktv.label("›", 28, Ktv.MUTED)
			step.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			rungs.add_child(step)
		rungs.add_child(_rung_panel(rung, chosen))


func _rung_panel(rung: Dictionary, chosen: String) -> PanelContainer:
	var id := str(rung["id"])
	var panel := PanelContainer.new()
	panel.name = "RungPanel_%s" % id
	panel.custom_minimum_size = Vector2(RUNG_WIDTH, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP  # (a click anywhere on it picks it)
	panel.gui_input.connect(func(event: InputEvent):
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and _season == 0:
			pick_rung(id))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	var pick := CheckBox.new()
	pick.name = "Rung_%s" % id
	var title := str(rung["short"])
	pick.text = title.left(1).to_upper() + title.substr(1)  # ("Network TV", not capitalize()'s "Network Tv")
	pick.focus_mode = Control.FOCUS_NONE
	pick.add_theme_font_size_override("font_size", 22)
	pick.add_theme_color_override("font_color", Ktv.CREAM)
	pick.add_theme_color_override("font_pressed_color", Ktv.CREAM)
	pick.button_group = ButtonGroup.new() if _rung_picks.is_empty() else (_rung_picks[0] as CheckBox).button_group
	Ktv.light_radios(pick)  # (Godot's own empty ones vanish on the dark)
	pick.tooltip_text = Text.tip("%s: %s\n%s" % [rung["word"], Glossary.hangul_tip(str(rung["word"])), rung["about"]])
	pick.button_pressed = id == chosen
	pick.toggled.connect(func(_on): _refresh())
	pick.disabled = _season > 0  # (between seasons: the verdict's)
	_rung_picks.append(pick)
	_rung_panels.append(panel)
	box.add_child(pick)
	var word := Ktv.label("%s %s" % [rung["word"], rung["english"]], 18, Ktv.YELLOW)
	word.name = "Word_%s" % id
	word.mouse_filter = Control.MOUSE_FILTER_PASS  # (its Korean on hover; a click still picks the rung)
	word.tooltip_text = Text.tip(Glossary.hangul_tip(str(rung["word"])))
	box.add_child(word)
	var about := Ktv.label(Ladder.describe(id), 15, Ktv.MUTED)
	about.name = "About_%s" % id
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size = Vector2(RUNG_WIDTH - 40, 0)
	about.mouse_filter = Control.MOUSE_FILTER_PASS
	about.tooltip_text = Text.tip(Glossary.hangul_tips(Ladder.describe(id)))
	box.add_child(about)
	if id == Ladder.FIRST and _season == 0:
		var game_pick := Ktv.label("THE GAME'S PICK", 12, RED)
		game_pick.name = "GamePick"
		box.add_child(game_pick)
	return panel


## The owner's casting photos (filled in by show_casting), with Three more and the regulars' news.
func _add_casting() -> void:
	var box := _panel("CastingPanel", CASTING_RECT)
	box.add_child(_heading("THE OWNER'S CASTING PHOTOS"))
	_casting_note = _note("The casting photographer comes once the tent's up." if _season == 0 else "The owner's cast: their face is the show's.", CASTING_RECT.size.x - 44)
	_casting_note.name = "CastingNote"
	box.add_child(_casting_note)
	_casting_row = HBoxContainer.new()
	_casting_row.name = "CastingPhotos"
	_casting_row.add_theme_constant_override("separation", 16)
	_casting_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_casting_row)
	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", 16)
	under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(under)
	_reshoot = Button.new()
	_reshoot.name = "CastingReshoot"
	_reshoot.text = "Three more (about half a minute)"
	_reshoot.tooltip_text = Text.tip("Have three more casting photos taken (about half a minute); the game picks the best of them again")
	_reshoot.focus_mode = Control.FOCUS_NONE
	_reshoot.add_theme_font_size_override("font_size", 18)
	_reshoot.visible = false
	_reshoot.pressed.connect(func(): reshoot_wanted.emit())
	under.add_child(_reshoot)
	_regulars_note = Ktv.label("", 16, Ktv.MUTED)
	_regulars_note.name = "CastingRegulars"
	_regulars_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_regulars_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_regulars_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	under.add_child(_regulars_note)


## Beside the casting photos, more of the show's setup: a row of three (behind the camera, the
## season, the content setting), then the owner and the bar's look. Between seasons, only the
## season and the content setting can change.
func _add_more() -> void:
	var width := floorf((MORE_RECT.size.x - 24) / 3.0)
	var camera := _small_panel("CameraPanel", 0, width, "BEHIND THE CAMERA", "Who films the show on their phone.")
	_add_radios(camera, "relation", SetupChoices.RELATIONS.keys().map(func(id): return [id, SetupChoices.RELATIONS[id]]), _season > 0,
		"The owner's niece or nephew films the show (and goes with it as it climbs). The game's pick: one or the other, by the bar.")
	var season := _small_panel("SeasonPanel", 1, width, "THE SEASON", "How many episodes a season.")
	_add_radios(season, "episodes", SetupChoices.SEASON_LENGTHS.map(func(n): return [n, "%d nights" % n]), false,
		"A season's length: the channel's verdict comes after its finale. 4 for a quick season; 8 is the show's own.", 2)
	var content := _small_panel("ContentPanel", 2, width, "CONTENT SETTING", "How far the show goes.")
	_add_radios(content, "content", ContentSetting.ORDER.map(func(id): return [id, ContentSetting.name_of(id)]), false, "")
	for pair in _picks["content"]:
		HoverCard.attach(pair[1] as CheckBox, ContentSetting.card(str(pair[0])))
	var rect := Rect2(MORE_RECT.position + Vector2(0, SMALL_HEIGHT + 12), Vector2(MORE_RECT.size.x, MORE_RECT.size.y - SMALL_HEIGHT - 12))
	var box := _panel("OwnerBarPanel", rect)
	box.add_child(_heading("THE OWNER & THE BAR", 20))
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(columns)
	var left := _column(columns)
	_add_menu(left, "gender", "The owner", SetupChoices.OWNER_GENDERS.keys(), func(id): return SetupChoices.OWNER_GENDERS[id], _start_with["owner"]["gender"])
	_add_menu(left, "age", "Their age", [""] + SetupChoices.OWNER_AGE_BANDS, func(id): return "Surprise me" if id == "" else "In their %s" % id, _start_with["owner"]["age"])
	_add_menu(left, "type", "Their kind", [""] + SetupChoices.OWNER_TYPES.keys(), func(id): return "Surprise me" if id == "" else str(SetupChoices.OWNER_TYPES[id]["name"]), _start_with["owner"]["type"])
	var right := _column(columns)
	for part in SetupChoices.LOOK_PARTS:
		_add_menu(right, part, {"sign": "The sign", "shape": "The cover", "tarp": "Its colour", "touch": "A touch"}[part], [""] + SetupChoices.look_options(part),
			SetupChoices.look_words, _start_with["look"][part])
	var note := _note("Changing the owner recasts them: the tent goes up again (about a minute), and you're back here with them." if _season == 0 else
		"The owner and the bar's look are the bar's own: they stay as they are.", rect.size.x - 44)
	note.name = "OwnerBarNote"
	note.add_theme_font_size_override("font_size", 15)
	box.add_child(note)


## One of the top row's three small panels (k: which, from the left), with its heading and a line.
func _small_panel(panel_name: String, k: int, width: float, title: String, line: String) -> VBoxContainer:
	var box := _panel(panel_name, Rect2(MORE_RECT.position + Vector2(k * (width + 12), 0), Vector2(width, SMALL_HEIGHT)))
	((box.get_parent() as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat).set_content_margin_all(14)  # (a small panel: less margin)
	box.add_theme_constant_override("separation", 4)
	box.add_child(_heading(title, 18))
	var said := Ktv.label(line, 14, Ktv.MUTED)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.custom_minimum_size = Vector2(width - 28, 0)
	box.add_child(said)
	return box


## A choice's radio buttons (offered: [[value, words]...]), the one it opened with ticked; locked:
## shown, not changeable; columns: side by side in a grid.
func _add_radios(box: VBoxContainer, key: String, offered: Array, locked: bool, tip: String, columns: int = 1) -> void:
	var holder: Container
	if columns > 1:
		var grid := GridContainer.new()
		grid.columns = columns
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 0)
		holder = grid
	else:
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 0)
		holder = list
	holder.name = "Picks_%s" % key
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(holder)
	var group := ButtonGroup.new()
	var made: Array = []
	for choice in offered:
		var pick := CheckBox.new()
		pick.name = "Pick_%s_%s" % [key, str(choice[0]) if str(choice[0]) != "" else "game"]
		pick.text = str(choice[1])
		pick.button_group = group
		pick.focus_mode = Control.FOCUS_NONE
		pick.add_theme_font_size_override("font_size", 15)
		pick.add_theme_color_override("font_color", Ktv.CREAM)
		pick.add_theme_color_override("font_pressed_color", Ktv.CREAM)
		pick.add_theme_color_override("font_disabled_color", Ktv.MUTED)
		Ktv.light_radios(pick)
		pick.button_pressed = str(choice[0]) == str(_start_with[key])
		pick.disabled = locked
		if tip != "":
			pick.tooltip_text = Text.tip(tip)
		pick.toggled.connect(func(_on): _refresh())
		holder.add_child(pick)
		made.append([choice[0], pick])
	_picks[key] = made


func _column(row: HBoxContainer) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	return column


## A drop-down for one of the owner's or the look's picks, beside its name ("" is Surprise me).
func _add_menu(column: VBoxContainer, key: String, title: String, ids: Array, words: Callable, chosen: String) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(line)
	var name_label := Ktv.label(title, 16, Ktv.MUTED)
	name_label.custom_minimum_size = Vector2(92, 0)
	line.add_child(name_label)
	var menu := OptionButton.new()
	menu.name = "Menu_%s" % key
	menu.focus_mode = Control.FOCUS_NONE
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu.add_theme_font_size_override("font_size", 16)
	for k in ids.size():
		menu.add_item(str(words.call(ids[k])), k)
	menu.selected = maxi(0, ids.find(chosen))
	menu.disabled = _season > 0
	menu.item_selected.connect(func(_k): _refresh())
	line.add_child(menu)
	_menus[key] = [menu, ids]


## The call sheet: the show at a glance, as it'll start.
func _add_call_sheet() -> void:
	var box := _panel("CallSheet", SHEET_RECT)
	box.add_child(_heading("THE CALL SHEET"))
	box.add_child(_note("The show at a glance, as it'll start.", SHEET_RECT.size.x - 44))
	var rows := VBoxContainer.new()  # (closer together than the panel's own: the guest's row too)
	rows.add_theme_constant_override("separation", 3)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rows)
	for row in [["bar", "The bar"], ["owner", "The owner"], ["kind", "The owner's kind"], ["look", "The bar's look"], ["starts", "Starts on"], ["season", "A season"],
			["content", "Content setting"], ["camera", "Behind the camera"], ["casting", "Casting photos"], ["regulars", "Regulars"], ["guest", "Booked guest"]]:
		var line := HBoxContainer.new()
		line.name = "Sheet_%s" % row[0]
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows.add_child(line)
		var what := Ktv.label(str(row[1]), 17, Ktv.MUTED)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(what)
		var value := Ktv.label("", 17, RED if row[0] == "starts" else Ktv.CREAM)
		value.name = "SheetValue_%s" % row[0]
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
		_sheet[row[0]] = value
		var rule := ColorRect.new()
		rule.color = EDGE
		rule.custom_minimum_size = Vector2(0, 1)
		rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rows.add_child(rule)
	(_sheet["bar"] as Label).text = "being named…"
	(_sheet["owner"] as Label).text = "being cast…"
	(_sheet["casting"] as Label).text = "not yet" if _season == 0 else "taken"
	(_sheet["regulars"] as Label).text = "after the owner's" if _season == 0 else "known to the bar"
	(_sheet["guest"] as Label).text = "Nobody"
	var rest := Control.new()
	rest.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rest)
	box.add_child(_note("Nothing's running while you're in here; the bar waits.", SHEET_RECT.size.x - 44))


## Under the call sheet: booking a guest for the first night (a star: there are no regulars yet);
## between seasons, a line saying it's done in the edit bay.
func _add_booking(offer: Dictionary) -> void:
	var box := _panel("BookingBox", BOOKING_RECT)
	if offer.is_empty():
		box.add_child(_heading("BOOKING A GUEST · 섭외", 20))
		box.add_child(_note("Book a guest in the edit bay, before any night.", BOOKING_RECT.size.x - 44))
		return
	booking = BookingPanel.new()
	box.add_child(booking)
	booking.build(offer, BOOKING_RECT.size.x - 44, 20)
	booking.changed.connect(_refresh)
	for typed in [booking.own_name, booking.own_famous]:
		(typed as LineEdit).text_submitted.connect(func(_text): done())  # (Enter in a box: Start the show)


## Along the bottom: a line, what's going on, then Start the show.
func _add_bottom() -> void:
	var line := ColorRect.new()
	line.color = EDGE
	line.position = Vector2(40, 980)
	line.size = Vector2(1840, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	var says := Ktv.label("You're the PD, setting up the show before its first episode. The game's picks are ticked: change what you like." if _season == 0 else
		"You're the PD, setting up season %d. Its length and the content setting can change; the rest is the bar's." % _season, 18, Ktv.MUTED)
	says.position = Vector2(40, 996)
	add_child(says)
	_problem = Ktv.label("", 18, RED)
	_problem.name = "SetupProblem"
	_problem.position = Vector2(40, 1026)
	add_child(_problem)
	var start := Button.new()
	_start = start
	start.name = "SetupDone"
	start.text = "Start the show  (Enter)" if _season == 0 else "Start season %d  (Enter)" % _season
	start.focus_mode = Control.FOCUS_NONE
	start.position = Vector2(1560, 998)
	start.size = Vector2(320, 50)
	start.add_theme_font_size_override("font_size", 21)
	start.add_theme_stylebox_override("normal", Ktv.pill(RED, 4, 0, 24, false))
	start.add_theme_stylebox_override("hover", Ktv.pill(RED.lightened(0.15), 4, 0, 24, false))
	start.add_theme_stylebox_override("pressed", Ktv.pill(RED.lightened(0.15), 4, 0, 24, false))
	for colour in ["font_color", "font_hover_color", "font_pressed_color"]:
		start.add_theme_color_override(colour, Ktv.INK)
	start.pressed.connect(done)
	add_child(start)


# --- The pieces ------------------------------------------------------------------------------

## A panel at a place on the screen; returns the box its contents go in.
func _panel(panel_name: String, rect: Rect2) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = panel_name
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Ktv.PANEL
	style.border_color = EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(22)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	return box


func _tag_style(colour: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(3)
	style.content_margin_left = 8
	style.content_margin_right = 8
	return style


func _heading(text: String, font_size: int = 24) -> Label:
	return Ktv.label(text, font_size, Ktv.ORANGE)


func _note(text: String, width: float) -> Label:
	var label := Ktv.label(text, 17, Ktv.MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(width, 0)
	return label


## The picked rung's panel framed in red, and the call sheet's "Starts on".
func _refresh() -> void:
	for k in _rung_panels.size():
		var on := (_rung_picks[k] as CheckBox).button_pressed
		var style := StyleBoxFlat.new()
		style.bg_color = Ktv.BACKGROUND
		style.border_color = RED if on else Color(Ktv.MUTED, 0.25)
		style.set_border_width_all(3 if on else 1)
		style.set_corner_radius_all(4)
		style.set_content_margin_all(18)
		(_rung_panels[k] as PanelContainer).add_theme_stylebox_override("panel", style)
	if _sheet.has("starts"):
		var chosen := choices()
		var short := str(Ladder.rung(str(chosen["rung"]))["short"])
		(_sheet["starts"] as Label).text = short.left(1).to_upper() + short.substr(1)
		(_sheet["season"] as Label).text = "%d episodes" % int(chosen["episodes"])
		(_sheet["content"] as Label).text = ContentSetting.name_of(str(chosen["content"]))
		(_sheet["camera"] as Label).text = str(SetupChoices.RELATIONS[chosen["relation"]])
		var kind := SetupChoices.owner_words(chosen["owner"])
		(_sheet["kind"] as Label).text = kind.left(1).to_upper() + kind.substr(1)
		var look_said := PackedStringArray()
		for part in SetupChoices.LOOK_PARTS:
			if str(chosen["look"][part]) != "":
				look_said.append(SetupChoices.look_words(str(chosen["look"][part])).to_lower())
		var look_text := ", ".join(look_said)
		(_sheet["look"] as Label).text = look_text.left(1).to_upper() + look_text.substr(1) if look_text != "" else "The AI's choice"
		if booking != null:
			(_sheet["guest"] as Label).text = booking.short_words()
		if _start != null and _season == 0:
			_start.text = "Recast the owner  (Enter)" if chosen["owner"] != _start_with["owner"] else "Start the show  (Enter)"


## The owner's casting photos, as they are: {"status": "waiting" (not yet), "shooting", "ready"
## or "none" (no face of their own: "why"), "faces": [{"texture", "score"}], "pick": the face's
## index, "can_reshoot", "owner": their name, "regulars": a line while the regulars' are taken, or "",
## "bar": the bar's name ("" while it's being named), "regulars_done" and "regulars_of": the
## regulars photographed so far, of how many (none yet: 0 of 0)}.
func show_casting(state: Dictionary) -> void:
	if _casting_note == null:
		return
	var who := str(state.get("owner", "the owner"))
	var faces: Array = state.get("faces", [])
	var status := str(state.get("status", "waiting"))
	match status:
		"shooting":
			_casting_note.text = "The casting photographer's taking %s's photos..." % who
		"ready":
			_casting_note.text = "%s's face on the show: the game's picked the photo that comes out cleanest. Click another to use it instead." % who
		"none":
			_casting_note.text = "No casting photos (%s): %s keeps a face from the show's library." % [state.get("why", "?"), who]
		_:
			_casting_note.text = "The casting photographer comes once the tent's up."
	_regulars_note.text = str(state.get("regulars", ""))
	for child in _casting_row.get_children():
		_casting_row.remove_child(child)
		child.queue_free()
	for k in faces.size():
		var picked := k == int(state.get("pick", -1))
		var frame := PanelContainer.new()
		frame.name = "CastingFrame_%d" % k
		var style := StyleBoxFlat.new()
		style.bg_color = Ktv.BACKGROUND
		style.border_color = RED if picked else Color(Ktv.MUTED, 0.5)
		style.set_border_width_all(5 if picked else 1)
		style.set_content_margin_all(6)
		frame.add_theme_stylebox_override("panel", style)
		var photo := TextureButton.new()
		photo.name = "CastingPhoto_%d" % k
		photo.texture_normal = faces[k]["texture"]
		photo.ignore_texture_size = true
		photo.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		photo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		photo.custom_minimum_size = Vector2(64 * PHOTO_SCALE, 80 * PHOTO_SCALE)
		photo.focus_mode = Control.FOCUS_NONE
		photo.tooltip_text = Text.tip(("%s's face on the show (the split's score %.3f: lower is cleaner)" if picked else "Use this one for %s's face (the split's score %.3f: lower is cleaner)") % [who, float(faces[k].get("score", 0.0))])
		photo.pressed.connect(func(): face_picked.emit(k))
		frame.add_child(photo)
		_casting_row.add_child(frame)
	_reshoot.visible = bool(state.get("can_reshoot", false)) or status == "shooting"
	_reshoot.disabled = not bool(state.get("can_reshoot", false))
	# The call sheet, as it comes.
	if who != "the owner":
		(_sheet["owner"] as Label).text = who
	if str(state.get("bar", "")) != "":
		(_sheet["bar"] as Label).text = str(state["bar"])
	(_sheet["casting"] as Label).text = {"ready": "%d taken, 1 picked" % faces.size(), "shooting": "being taken…", "none": "the library's face"}.get(status, "not yet")
	if int(state.get("regulars_of", 0)) > 0:
		(_sheet["regulars"] as Label).text = "%d of %d photographed" % [int(state.get("regulars_done", 0)), int(state["regulars_of"])]


## The bar's and the owner's names on the call sheet (between seasons: they're known).
func show_names(bar_name: String, owner_name: String) -> void:
	(_sheet["bar"] as Label).text = bar_name
	(_sheet["owner"] as Label).text = owner_name


## Picks a rung (as clicking it does).
func pick_rung(id: String) -> void:
	for pick in _rung_picks:
		if str((pick as CheckBox).name) == "Rung_%s" % id:
			(pick as CheckBox).button_pressed = true


## What's picked now: the setup (SetupChoices).
func choices() -> Dictionary:
	var chosen := _start_with.duplicate(true)
	if chosen.is_empty():
		chosen = SetupChoices.defaults()
	for k in _rung_picks.size():
		if (_rung_picks[k] as CheckBox).button_pressed:
			chosen["rung"] = str(Ladder.RUNGS[k]["id"])
	for key in _picks:
		for pair in _picks[key]:
			if (pair[1] as CheckBox).button_pressed:
				chosen[key] = pair[0]
	for key in _menus:
		var menu: OptionButton = _menus[key][0]
		var value := str(_menus[key][1][maxi(0, menu.selected)])
		if key in ["gender", "age", "type"]:
			chosen["owner"][key] = value
		else:
			chosen["look"][key] = value
	return chosen


## Picks one of a choice's radio buttons by its value (as clicking it does): "episodes", 3.
func pick_choice(key: String, value: Variant) -> void:
	for pair in _picks.get(key, []):
		if str(pair[0]) == str(value):
			(pair[1] as CheckBox).button_pressed = true


## Picks one of the owner's or the look's drop-downs by its id ("" is Surprise me).
func pick_menu(key: String, id: String) -> void:
	var menu: OptionButton = _menus[key][0]
	menu.select(maxi(0, (_menus[key][1] as Array).find(id)))
	_refresh()


## "Start the show": closes it with what's picked.
func done() -> void:
	if _done:
		return
	var chosen := choices()
	if booking != null:
		var booked := booking.value()
		if str(booked["problem"]) != "":
			_problem.text = str(booked["problem"])
			return
		chosen["booking"] = booked["booking"]  # (taken off before SetupChoices.tidy: visit.gd _open_setup)
	_done = true
	finished.emit(chosen)
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:  # (Esc is the menu's, on every screen: ui/game_menu.gd)
		done()
		get_viewport().set_input_as_handled()
