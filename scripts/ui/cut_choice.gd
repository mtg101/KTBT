extends Control
## 3am: how tonight's episode goes out (편집, the edit) (rules/pin_cut.gd; the mockup's
## docs/mockups/3am-cut.html). Over the whole window, the closed tent dimmed behind: the writers'
## cut (picked to start with: the night's biggest moments, a steady part of the rating) beside
## the PD's (their pins, each marked worth keeping or ordinary: a bet). A bar runs down, and the
## writers' goes out when it's done: it never waits. No pins: "Your cut" greyed, its hover says
## why. Emits picked once, with "writers" or "pd" and how ("click" or "time"). Under the bar, the
## next-episode teaser's switch (rules/next_time.gd): STRAIGHT or 🎣 BAIT, read as teaser_switch
## once a cut's picked ("" left alone: the writers decide). Enter (or its button, or clicking a
## card or the switch) is the PD stepping in, as everywhere else: the bar stops, and it waits as
## long as they like; a card clicked is lit, and Cut it (or Enter again) sends the lit one out.

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const PinCut = preload("res://scripts/rules/pin_cut.gd")
const Names = preload("res://scripts/rules/names.gd")

signal picked(by: String, how: String)

const SCREEN := Vector2(1920, 1080)
const CARD := Vector2(560, 390)  # (three two-line pins and the foot fit: 2 Dec, 330 let the foot fall out)
const FACE := Vector2(40, 50)
const MOOD_COLOURS := {"sad": Color("7ec8ff"), "funny": Ktv.YELLOW, "warm": Ktv.MINT, "sweet": Ktv.PINK, "shock": Color("ff9a5a"), "awkward": Ktv.MUTED, "roast": Color("ff6f6f")}
const SWITCH_TIP := "The teaser for tomorrow's episode (다음 회 예고) plays next, cut from tonight. Bait (낚시 예고) misleads on purpose: more on tomorrow's rating, unless you baited in the last three nights. Flip it before you pick a cut; left alone, the writers decide."
const NO_PINS := "Pin a line or two during the night (the 📌 beside a line in the transcript) to cut your own."

var writers_card: Button
var yours_card: Button
var countdown: ProgressBar
var countdown_text: Label
var _seconds := PinCut.SECONDS
var _left := PinCut.SECONDS
var _done := false
var _can_pick_yours := false
var teaser_switch := ""  # the next-episode teaser: "straight", "bait", or "" (left to the writers)
var straight_button: Button
var step_in_button: Button
var stepped_in := false  # the PD pressed Enter (or clicked a card or the switch): no countdown, it waits for Cut it
var selected := "writers"  # the cut lit: what Cut it sends out
var cut_button: Button
var bait_button: Button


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
	var note := Ktv.label("How does tonight go out? The writers' cut is safe; yours is built on your pins, and pays off as well as they were picked. Either one's where tomorrow's \"Previously on…\" starts (the full edit suite's still there when the bar opens).", 17, Ktv.MUTED)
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
	writers_card.pressed.connect(select.bind("writers"))
	var good := PinCut.good(pins)
	yours_card = _card("YoursCut", "YOUR CUT", "Built on your %s. Lines worth keeping pay more than the writers'; ordinary lines, less." % ("pin" if pins.size() == 1 else "%d pins" % pins.size()) if _can_pick_yours else "No pins kept tonight.",
		("A bet · %d of %d worth keeping" % [good, pins.size()]) if _can_pick_yours else "")
	cards.add_child(yours_card)
	var your_rows: VBoxContainer = yours_card.get_node("Box/Rows")
	for pin in pins:
		var reason := str(pin.get("why", "ordinary"))
		var keeping := PinCut.worth_keeping(reason)
		your_rows.add_child(_row(pin.get("face", null), "%s: «%s»" % [Names.given_name(str(pin.get("speaker", ""))), Text.shorten(str(pin.get("text", "")), 54)],
			"★ WORTH KEEPING" if keeping else "ORDINARY", Ktv.PINK if keeping else Ktv.MUTED, str(PinCut.WHY.get(reason, ""))))
	if _can_pick_yours:
		yours_card.pressed.connect(select.bind("pd"))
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
	column.add_child(_teaser_row())
	step_in_button = Button.new()
	step_in_button.name = "CutStepIn"
	step_in_button.text = "✂  Step in as the PD  (Enter)"
	step_in_button.focus_mode = Control.FOCUS_NONE
	step_in_button.custom_minimum_size = Vector2(360, 52)
	step_in_button.position = Vector2(60, SCREEN.y - 90)
	step_in_button.add_theme_color_override("font_color", Color("ff4f6d"))
	step_in_button.tooltip_text = Text.tip("Stop the clock: take as long as you like over the cut and the teaser, then click a cut to send it out.")
	step_in_button.pressed.connect(step_in)
	add_child(step_in_button)
	cut_button = Button.new()
	cut_button.name = "CutIt"
	cut_button.text = "✂  Cut it  (Enter)"
	cut_button.focus_mode = Control.FOCUS_NONE
	cut_button.custom_minimum_size = Vector2(260, 52)
	cut_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cut_button.tooltip_text = Text.tip("Send tonight out with the cut that's lit, and the teaser as the switch says.")
	cut_button.pressed.connect(func(): choose(selected, "click"))
	column.add_child(cut_button)
	_show_picked("writers")
	_tick_text()
	Ambience.screen("screen_tape", "3am: tonight's cut, the writers' or the PD's")


## The teaser's switch: a heading, STRAIGHT and 🎣 BAIT, and what happens when it's left.
func _teaser_row() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "TeaserSwitch"
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.tooltip_text = Text.tip(SWITCH_TIP)
	var style := StyleBoxFlat.new()
	style.bg_color = Ktv.PANEL
	style.border_color = Color("3a3760")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var heading := Ktv.label("NEXT TIME'S TEASER", 14, Ktv.ORANGE)
	heading.mouse_filter = Control.MOUSE_FILTER_PASS
	heading.tooltip_text = Text.tip(SWITCH_TIP)
	row.add_child(heading)
	straight_button = _switch_button("TeaserStraight", "STRAIGHT")
	straight_button.pressed.connect(flip.bind("straight"))
	row.add_child(straight_button)
	bait_button = _switch_button("TeaserBait", "🎣 낚시 · BAIT")
	bait_button.tooltip_text = Text.tip("낚시 (naksi): fishing, bait. A bait teaser cuts lines short and promises more than happened; tomorrow's \"Previously on…\" owns up (낚시 인정).")
	bait_button.pressed.connect(flip.bind("bait"))
	row.add_child(bait_button)
	var left := Ktv.label("left alone, the writers decide", 15, Ktv.MUTED)
	left.name = "TeaserLeft"
	row.add_child(left)
	_show_switch()
	return panel


func _switch_button(button_name: String, words: String) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 14)
	return button


## The PD flips the teaser's switch (before a cut's picked).
func flip(which: String) -> void:
	if _done:
		return
	teaser_switch = which
	_show_switch()
	step_in()
	Ambience.screen("screen_tape", "3am: the teaser, %s" % which)


func _show_switch() -> void:
	for pair in [[straight_button, "straight"], [bait_button, "bait"]]:
		var button: Button = pair[0]
		var lit: bool = teaser_switch == pair[1]
		var on := Ktv.pill(Ktv.YELLOW if pair[1] == "straight" else Color("7ec8ff"), 3, 0, 9, false)
		var off := Ktv.pill(Color.TRANSPARENT, 3, 1, 8, false)
		off.border_color = Color("4a4770")
		for state in ["normal", "hover", "pressed", "focus"]:
			button.add_theme_stylebox_override(state, on if lit else off)
		button.add_theme_color_override("font_color", Ktv.INK if lit else Ktv.MUTED)
		button.add_theme_color_override("font_hover_color", Ktv.INK if lit else Ktv.LIGHT)
	var left := (straight_button.get_parent() as Node).get_node_or_null("TeaserLeft") as Label if straight_button.get_parent() != null else null
	if left != null:
		left.text = "left alone, the writers decide" if teaser_switch == "" else ("played straight" if teaser_switch == "straight" else "bait: it owns up tomorrow")


## A card clicked: lit as the cut to send out (Cut it sends it), and the clock stops.
func select(by: String) -> void:
	if _done or (by == "pd" and not _can_pick_yours):
		return
	selected = by
	_show_picked(by)
	step_in()
	Ambience.screen("screen_tape", "3am: the %s cut lit" % ("PD's" if by == "pd" else "writers'"))


## The PD steps in (Enter, a card or the switch): the countdown stops, and it waits for Cut it.
func step_in() -> void:
	if _done or stepped_in:
		return
	stepped_in = true
	countdown.visible = false
	step_in_button.visible = false
	_tick_text()
	Ambience.screen("screen_clock", "3am: the PD steps in on tonight's cut")


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER):
		get_viewport().set_input_as_handled()
		if stepped_in:
			choose(selected, "click")  # (Enter again: Cut it)
		else:
			step_in()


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
	if _done or countdown == null or stepped_in:
		return
	_left -= delta
	countdown.value = clampf(_left / _seconds, 0.0, 1.0)
	_tick_text()
	if _left <= 0.0:
		choose("writers", "time")


func _tick_text() -> void:
	if countdown_text != null:
		countdown_text.text = "The PD's stepped in: take your time · pick a cut and the teaser, then Cut it" if stepped_in 			else "Going out with the writers' cut in %ds · Enter, or click a cut, to step in and take your time" % maxi(ceili(_left), 0)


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
