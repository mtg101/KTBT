extends Control
## The production meeting (방송 준비): while a new bar's being made, the PD can step in (from the
## loading screen, or Enter) and set the show up before its first episode. Full screen, the game's
## defaults picked, so the PD only changes what they want. Laid out as the agreed mockup
## (docs/mockups/production-meeting.html): where the show starts, as a ladder of three panels
## (rules/ladder.gd: a new bar's starts on the phone stream; starting higher skips the climb,
## mostly for trying the rungs out); the owner's casting photos below (faces of their own:
## visit.gd _cast_owner_face shows them here as they come, show_casting; the game's pick framed in
## the camera's red, the PD can choose another or have three more taken); space beside them for
## more of the show's setup (later stages: left empty); and the call sheet on the right, the show
## at a glance as it'll start (only what's there to choose or know so far).
## Nothing's running while it's open, and the bar waits for it. "Start the show" (Enter) closes
## it with what's picked (Esc is the game's menu, on every screen).

const Ladder = preload("res://scripts/rules/ladder.gd")
const Text = preload("res://scripts/rules/text.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")

## What's chosen: {"rung"}.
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
const SHEET_RECT := Rect2(1420, 110, 460, 848)
const RUNG_WIDTH := 410.0

var _rung_picks: Array = []  # CheckBoxes, one a rung, lowest first
var _rung_panels: Array = []  # ...each one's panel, framed red when picked
var _done := false
var _casting_note: Label
var _casting_row: HBoxContainer
var _reshoot: Button
var _regulars_note: Label
var _sheet: Dictionary = {}  # the call sheet's values: "bar", "owner", "starts", "season", "casting", "regulars" -> Label
const PHOTO_SCALE := 2  # the casting photos: the portrait's pixels two to one, never smoothed


func _init() -> void:
	name = "ShowSetup"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP  # it's open: nothing behind it gets clicked
	z_index = 40


## Opens it with what's chosen so far (the game's defaults to start with).
func open(start_with: Dictionary = {}) -> void:
	var dim := ColorRect.new()
	dim.color = Color(Ktv.BACKGROUND, 0.98)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_add_heading()
	_add_ladder(str(start_with.get("rung", Ladder.FIRST)))
	_add_casting()
	_add_call_sheet()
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
	var tag := Ktv.label("BEFORE EP 1", 20, Ktv.INK)
	tag.name = "SetupTag"
	tag.add_theme_stylebox_override("normal", _tag_style(Ktv.PINK))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	var status := Ktv.label("●  THE PRODUCTION MEETING · THE TENT'S GOING UP", 17, RED)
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
	var about := Ktv.label("A new show starts on the phone and climbs season by season. Starting higher skips the climb.", 16, Ktv.MUTED)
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
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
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
	if id == Ladder.FIRST:
		var game_pick := Ktv.label("THE GAME'S PICK", 12, RED)
		game_pick.name = "GamePick"
		box.add_child(game_pick)
	return panel


## The owner's casting photos (filled in by show_casting), with Three more and the regulars' news.
func _add_casting() -> void:
	var box := _panel("CastingPanel", CASTING_RECT)
	box.add_child(_heading("THE OWNER'S CASTING PHOTOS"))
	_casting_note = _note("The casting photographer comes once the tent's up.", CASTING_RECT.size.x - 44)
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
	# (beside the photos: more of the show's setup and booking a guest come in later stages; their space is left empty)


## The call sheet: the show at a glance, as it'll start.
func _add_call_sheet() -> void:
	var box := _panel("CallSheet", SHEET_RECT)
	box.add_child(_heading("THE CALL SHEET"))
	box.add_child(_note("The show at a glance, as it'll start.", SHEET_RECT.size.x - 44))
	for row in [["bar", "The bar"], ["owner", "The owner"], ["starts", "Starts on"], ["season", "A season"], ["casting", "Casting photos"], ["regulars", "Regulars"]]:
		var line := HBoxContainer.new()
		line.name = "Sheet_%s" % row[0]
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(line)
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
		box.add_child(rule)
	(_sheet["bar"] as Label).text = "being named…"
	(_sheet["owner"] as Label).text = "being cast…"
	(_sheet["season"] as Label).text = "%d episodes" % Ladder.EPISODES
	(_sheet["casting"] as Label).text = "not yet"
	(_sheet["regulars"] as Label).text = "after the owner's"
	var rest := Control.new()
	rest.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rest)
	box.add_child(_note("Nothing's running while you're in here; the bar waits.", SHEET_RECT.size.x - 44))


## Along the bottom: a line, what's going on, then Start the show.
func _add_bottom() -> void:
	var line := ColorRect.new()
	line.color = EDGE
	line.position = Vector2(40, 980)
	line.size = Vector2(1840, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	var says := Ktv.label("You're the PD, setting up the show before its first episode. The game's picks are ticked: change what you like.", 18, Ktv.MUTED)
	says.position = Vector2(40, 1010)
	add_child(says)
	var start := Button.new()
	start.name = "SetupDone"
	start.text = "Start the show  (Enter)"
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


func _heading(text: String) -> Label:
	return Ktv.label(text, 24, Ktv.ORANGE)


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
		var short := str(Ladder.rung(str(choices()["rung"]))["short"])
		(_sheet["starts"] as Label).text = short.left(1).to_upper() + short.substr(1)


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


## Picks a rung (as clicking it does).
func pick_rung(id: String) -> void:
	for pick in _rung_picks:
		if str((pick as CheckBox).name) == "Rung_%s" % id:
			(pick as CheckBox).button_pressed = true


## What's picked now: {"rung"}.
func choices() -> Dictionary:
	for k in _rung_picks.size():
		if (_rung_picks[k] as CheckBox).button_pressed:
			return {"rung": str(Ladder.RUNGS[k]["id"])}
	return {"rung": Ladder.FIRST}


## "Start the show": closes it with what's picked.
func done() -> void:
	if _done:
		return
	_done = true
	finished.emit(choices())
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:  # (Esc is the menu's, on every screen: ui/game_menu.gd)
		done()
		get_viewport().set_input_as_handled()
