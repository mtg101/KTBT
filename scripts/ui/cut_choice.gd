extends Control
## 3am: how tonight's episode goes out (편집, the edit), one click (rules/pin_cut.gd; the mockup's
## docs/mockups/3am-cut.html). Over the whole window, the closed tent dimmed behind: the writers'
## cut (picked to start with: the night's biggest moments, a steady part of the rating) beside
## the PD's (their pins, each marked worth keeping or ordinary: a bet). A bar runs down, and the
## writers' goes out when it's done: it never waits. No pins: "Your cut" greyed, its hover says
## why. Emits picked once, with "writers" or "pd" and how ("click" or "time").

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const PinCut = preload("res://scripts/rules/pin_cut.gd")
const Names = preload("res://scripts/rules/names.gd")

signal picked(by: String, how: String)

const SCREEN := Vector2(1920, 1080)
const CARD := Vector2(560, 330)
const FACE := Vector2(40, 50)
const MOOD_COLOURS := {"sad": Color("7ec8ff"), "funny": Ktv.YELLOW, "warm": Ktv.MINT, "sweet": Ktv.PINK, "shock": Color("ff9a5a"), "awkward": Ktv.MUTED, "roast": Color("ff6f6f")}
const NO_PINS := "Pin a line or two during the night (the 📌 beside a line in the transcript) to cut your own."

var writers_card: Button
var yours_card: Button
var countdown: ProgressBar
var countdown_text: Label
var _seconds := PinCut.SECONDS
var _left := PinCut.SECONDS
var _done := false
var _can_pick_yours := false


func _init() -> void:
	name = "CutChoice"
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_STOP  # (the tent behind takes no clicks while it's up)
	z_index = 30


## Shows the choice. pins: PinCut.judged's, with "face" (a Texture2D, or null); moments: the
## writers' [{"text", "mood"}] (up to three); tag: the episode's ("S1 · EP 5"); seconds: how long
## before the writers' cut goes out (scaled by the caller in tests).
func open(pins: Array, moments: Array, tag: String, seconds: float) -> void:
	_seconds = maxf(seconds, 0.01)
	_left = _seconds
	_can_pick_yours = not pins.is_empty()
	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.035, 0.09, 0.82)
	dim.size = SCREEN
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var column := VBoxContainer.new()
	column.position = Vector2(0, 110)
	column.size = Vector2(SCREEN.x, 0)
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.add_theme_constant_override("separation", 26)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	var heading := HBoxContainer.new()
	heading.alignment = BoxContainer.ALIGNMENT_CENTER
	heading.add_theme_constant_override("separation", 18)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(heading)
	var title := Ktv.label("3AM · 편집 · TONIGHT'S CUT", 40, Ktv.CREAM, 6)
	title.name = "CutTitle"
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.tooltip_text = Text.tip("편집 (pyeonjip): the edit, how an episode's cut. Pick how tonight goes out: the writers' cut, or yours from your pins.")
	heading.add_child(title)
	var pill := Ktv.label(tag, 16, Ktv.INK)
	pill.add_theme_stylebox_override("normal", Ktv.pill(Ktv.PINK, 3, 0, 10, false))
	heading.add_child(pill)
	var note := Ktv.label("How does tonight go out? One click. The writers' cut is safe; yours is built on your pins, and pays off as well as they were picked. Either one's where tomorrow's \"Previously on…\" starts (the full edit suite's still there when the bar opens).", 17, Ktv.MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(1100, 0)
	note.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(note)
	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 40)
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(cards)
	writers_card = _card("WritersCut", "THE WRITERS' CUT", "Built on the night's biggest moments. A steady part of the rating, whatever you pinned.",
		"Steady · the rating's hover says what it added")
	cards.add_child(writers_card)
	var writers_rows: VBoxContainer = writers_card.get_node("Box/Rows")
	if moments.is_empty():
		writers_rows.add_child(_row(null, "The night as it happened", "", Color.TRANSPARENT, ""))
	for moment in moments.slice(0, 3):
		var mood := str(moment.get("mood", ""))
		writers_rows.add_child(_row(null, str(moment.get("text", "")), mood.to_upper(), MOOD_COLOURS.get(mood, Ktv.MUTED), ""))
	writers_card.pressed.connect(choose.bind("writers", "click"))
	var good := PinCut.good(pins)
	yours_card = _card("YoursCut", "YOUR CUT", "Built on your %s. Lines worth keeping pay more than the writers'; ordinary lines, less." % ("pin" if pins.size() == 1 else "%d pins" % pins.size()) if _can_pick_yours else "No pins kept tonight.",
		("A bet · %d of %d worth keeping" % [good, pins.size()]) if _can_pick_yours else "")
	cards.add_child(yours_card)
	var your_rows: VBoxContainer = yours_card.get_node("Box/Rows")
	for pin in pins:
		var reason := str(pin.get("why", "ordinary"))
		var keeping := PinCut.worth_keeping(reason)
		your_rows.add_child(_row(pin.get("face", null), "%s: «%s»" % [Names.given_name(str(pin.get("speaker", ""))), Text.shorten(str(pin.get("text", "")), 60)],
			"★ WORTH KEEPING" if keeping else "ORDINARY", Ktv.PINK if keeping else Ktv.MUTED, str(PinCut.WHY.get(reason, ""))))
	if _can_pick_yours:
		yours_card.pressed.connect(choose.bind("pd", "click"))
	else:
		yours_card.disabled = true
		yours_card.modulate = Color(1, 1, 1, 0.45)
		yours_card.tooltip_text = Text.tip(NO_PINS)
		your_rows.add_child(_row(null, NO_PINS, "", Color.TRANSPARENT, ""))
	var bar_box := VBoxContainer.new()
	bar_box.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_box.add_theme_constant_override("separation", 8)
	bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(bar_box)
	countdown = ProgressBar.new()
	countdown.name = "CutCountdown"
	countdown.show_percentage = false
	countdown.max_value = 1.0
	countdown.value = 1.0
	countdown.custom_minimum_size = Vector2(1160, 8)
	countdown.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	countdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = Ktv.PINK
	fill.set_corner_radius_all(4)
	var empty := StyleBoxFlat.new()
	empty.bg_color = Color("2a2848")
	empty.set_corner_radius_all(4)
	countdown.add_theme_stylebox_override("fill", fill)
	countdown.add_theme_stylebox_override("background", empty)
	bar_box.add_child(countdown)
	countdown_text = Ktv.label("", 15, Ktv.MUTED)
	countdown_text.name = "CutCountdownText"
	countdown_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar_box.add_child(countdown_text)
	_show_picked("writers")
	_tick_text()
	Ambience.screen("screen_tape", "3am: tonight's cut, the writers' or the PD's")


## A cut picked (a click, the bar running out, or the autopilot): once.
func choose(by: String, how: String) -> void:
	if _done or (by == "pd" and not _can_pick_yours):
		return
	_done = true
	_show_picked(by)
	if how == "click":
		Ambience.screen("screen_tape", "3am: the %s cut picked" % ("PD's" if by == "pd" else "writers'"))
	picked.emit(by, how)


func _process(delta: float) -> void:
	if _done or countdown == null:
		return
	_left -= delta
	countdown.value = clampf(_left / _seconds, 0.0, 1.0)
	_tick_text()
	if _left <= 0.0:
		choose("writers", "time")


func _tick_text() -> void:
	if countdown_text != null:
		countdown_text.text = "Going out with the writers' cut in %ds · click a cut to pick it" % maxi(ceili(_left), 0)


## Which card's lit as picked.
func _show_picked(by: String) -> void:
	for pair in [[writers_card, "writers"], [yours_card, "pd"]]:
		var card: Button = pair[0]
		if card == null:
			continue
		var lit: bool = pair[1] == by
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			card.add_theme_stylebox_override(state, _card_style(lit, state == "hover" and not lit))
		var tag: Label = card.get_node("Box/Head/Tag")
		tag.text = "✓ PICKED" if lit else ("CLICK TO PICK" if card.disabled == false else "")
		tag.add_theme_color_override("font_color", Ktv.INK if lit else Ktv.MUTED)
		tag.add_theme_stylebox_override("normal", Ktv.pill(Ktv.PINK if lit else Color.TRANSPARENT, 3, 0 if lit else 1, 8, false))


func _card_style(lit: bool, hovered: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Ktv.PANEL.lightened(0.05) if hovered else Ktv.PANEL
	style.border_color = Ktv.PINK if lit else Color("3a3760")
	style.set_border_width_all(3 if lit else 2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(22)
	return style


## A cut's card: a button holding its heading, its "picked" tag, a note, its rows and a foot.
func _card(card_name: String, heading: String, note_text: String, foot: String) -> Button:
	var card := Button.new()
	card.name = card_name
	card.custom_minimum_size = CARD
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var box := VBoxContainer.new()
	box.name = "Box"
	box.add_theme_constant_override("separation", 14)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.position = Vector2(24, 22)
	box.size = CARD - Vector2(48, 44)
	card.add_child(box)
	var head := HBoxContainer.new()
	head.name = "Head"
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	var title := Ktv.label(heading, 22, Ktv.ORANGE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var tag := Ktv.label("", 14, Ktv.INK)
	tag.name = "Tag"
	head.add_child(tag)
	var note := Ktv.label(note_text, 15, Ktv.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(CARD.x - 48, 0)
	box.add_child(note)
	var rows := VBoxContainer.new()
	rows.name = "Rows"
	rows.add_theme_constant_override("separation", 10)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(rows)
	var footer := Ktv.label(foot, 15, Ktv.LIGHT)
	footer.name = "Foot"
	box.add_child(footer)
	return card


## One row: a face (or none), its words, and a chip (its mood, or worth keeping) with a hover.
func _row(face: Variant, words: String, chip: String, chip_colour: Color, chip_tip: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if face is Texture2D:
		var picture := TextureRect.new()
		picture.texture = face
		picture.custom_minimum_size = FACE
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(picture)
	var said := Ktv.label(words, 16, Ktv.LIGHT)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.custom_minimum_size = Vector2(300, 0)
	row.add_child(said)
	if chip != "":
		var label := Ktv.label(chip, 11, Ktv.INK)
		label.add_theme_stylebox_override("normal", Ktv.pill(chip_colour, 3, 0, 6, false))
		if chip_tip != "":
			label.mouse_filter = Control.MOUSE_FILTER_PASS
			label.tooltip_text = Text.tip(chip_tip)
		row.add_child(label)
	return row
