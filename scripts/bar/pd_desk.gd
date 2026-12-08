extends RefCounted
## The PD's desk: what the player has to work with, beside the transcript. Tonight's hand of
## plant cards (dealt from their own dice, aimed at whoever the camera's on), the box a
## write-in card is typed in (on the desk, never a pop-up), the edit (a big moment's spins,
## for two seconds), and the camera's "● REC" in the top bar with the viewfinder round
## whoever it's on. Nothing here pauses the night.
## The tent's scene decides what a card does to the night (the weather, an arrival, a round:
## given here as happens) and who's here; this keeps the hand, shows it, and takes the
## player's clicks and typing. (Part 12 of splitting visit.gd: see DEVLOG.md, 17 November 2026.)

const Plants = preload("res://scripts/rules/plants.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const Talk = preload("res://scripts/rules/talk.gd")
const Text = preload("res://scripts/rules/text.gd")
const Names = preload("res://scripts/rules/names.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Draw = preload("res://scripts/bar/draw.gd")
const Night = preload("res://scripts/bar/night.gd")
const PdCamera = preload("res://scripts/bar/camera.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const Leads = preload("res://scripts/rules/leads.gd")
const HoverButton = preload("res://scripts/ui/hover_button.gd")
const HoverCard = preload("res://scripts/ui/hover_card.gd")

const CAMERA_RED := Color("ff4f6d")  # the camera's REC (the shock caption's red)
const KIND_COLOURS := {"event": Ktv.MINT, "write": Ktv.PINK, "sponsor": Ktv.YELLOW}  # (the cards' stripes)
const KIND_STRIPES := {"event": "mint", "write": "pink", "sponsor": "yellow"}  # (... and their hover cards', HoverCard.STRIPES)
const CARD_COLUMNS := 3  # the cards, three to a row
const CARD_HEIGHT := 40.0  # ... each one line, this tall (8 Dec: shorter, to make room for the camera board)
const STRIP_HEIGHT := 26.0  # the status strip: one line
const LEADS_HEIGHT := 20.0  # the leads under it: one smaller line (the worst-case desk has a few pixels to spare)
const MAX_PINS := 3  # lines kept for the episode a night ("Previously on…" is three things): a fourth drops the oldest
const PINS_HEADING := 190.0  # (the pins' strip: "📌 Pinned 0/3  📌 a line", then the three)
const PIN_MOST := 30  # (a pinned line on the desk, cut short: one line, so the desk doesn't jump as pins come and go)
const CAMERA_MOST := 34  # (who the camera's on, cut short: one line)
const REQUEST_MOST := 36  # (a viewer's request, cut short: one line with the leads)
const LIVE_RED := Color("e0413a")  # a request from the phone stream's live chat (as its board at 3am: ui/viewer_comments.gd)
const STAY_LEFT := 20.0  # game minutes someone needs left for a card picked for them (a pair: both)
const NEW_MINUTES := 30.0  # a card dealt later says "new" on the desk for this long (game minutes)
## What a PD is, on the desk's title's hover.
const PD_MEANS := "PD: the producer-director, who makes a Korean TV show: picks whose story the camera follows, and sets things up to see what happens. That's you: the tent runs itself, and nothing you do here pauses it."

## The desk while the crew run it (an autoplay batch): its clicks are theirs, not the player's.
const EDIT_MEANS := "The edit: a big moment's caption, and how it airs is your call. Pick its spin before the bar runs out (1, 2, 3), or the AI's own goes out. Nothing waits for you."
const EDIT_BACK := Color(0.16, 0.03, 0.06, 0.96)  # the edit popup's ground (a dark red, under the camera's red frame)
const CREW_HAS_IT := "The crew are at the desk (Let the crew run it): stop them from the menu to play it yourself."

var night: Night  # tonight (its stats)
var crew_running := false  # the crew have the desk (autoplay): a click does nothing; the crew play it in code (play, air_edit)
var camera: PdCamera  # who the show's following (a new one each night)

# Tonight's hand.
var hand: Array = []  # tonight's plant cards (Plants.CARDS ids): four as the night opens, more as it goes (see tick)
var pack: Array = []  # ... what's left to deal tonight, in order (Plants.pack)
var next_deal := float(Plants.FIRST_DEAL)  # game minutes: when the next card's dealt
var last_deal := float(Plants.LAST_DEAL)  # ...and none after this (tonight's closing, less Plants.LAST_DEAL_BEFORE)
var next_look := 0.0  # ... and when it next looks for a card from what's happening (Plants.situations)
var dealt_at := {}  # card -> when it was dealt (game minutes; the opening hand's aren't here)
var why := {}  # card -> why it was dealt, for a card from what's happening ("Kim Ji-ho's drinking alone…")
var clock := 0.0  # the night's clock, as tick last saw it
var ahead := {}  # write-in card -> what the PD's written for it ahead, to play later with one click
var played: Array = []  # ... and the ones played
var picked := {}  # card -> the Guest the game picked for it (with nobody on camera), until it's played
var card_what := {}  # card -> what it is tonight (its variant), picked as it's dealt, so a write-in says it before you type
var dice := RandomNumberGenerator.new()  # the cards' own (dealing them never shifts anything else's rolls)
var writing_card := ""  # the write-in card being typed ("": none)
var edit := {}  # the edit up on the desk: {"spins", "reply", "lines", "names", "roll"} ({}: none)
var pins: Array = []  # lines the PD's kept for the episode, oldest first: {"id", "speaker", "text", "at"}
var leads: Array = []  # tonight's leads (rules/leads.gd: {"kind", "who", "words", "why"}), the tent's to set
var request := {}  # a viewer's request up now (Leads.request), {} for none

# What the tent tells the desk, and does for it.
var now: Callable  # () -> what the cards need to know right now (Plants.why_not)
var guests: Callable  # () -> everyone at the counter (Guests)
var pair_partner: Callable  # (guest) -> who a pair's card would pair them with, or null
var alone: Callable  # (guest) -> whether they're drinking alone (not chatting, nobody with them): a blind date's for them
var cat: Callable  # () -> the tent's cat ({} if there isn't one)
var owner_called: Callable  # () -> the owner as the desk names them ("Kim Soon-ok (Ajumma)")
var happens: Callable  # (card, text, aimed, what): a card's played, and the tent makes it happen
var airs: Callable  # (k, spins, reply, lines, names, roll): the edit's spin k goes out
var link: Callable  # (meta): a link clicked on the desk (a pinned line's "pin:N": let it go)
var follow: Callable  # (who, from_request): a lead clicked on the desk: the camera follows "who" (a name, "cat", "owner")

# On screen.
var panel: PanelContainer  # the desk itself
var root: VBoxContainer  # everything on it, top to bottom (never scrolled: fit() says whether it fits)
var text: RichTextLabel  # the status strip: the camera, the cards to play
var leads_text: RichTextLabel  # under it, the leads: a viewer's request first, then up to three things worth watching
var card_area: MarginContainer  # the cards, with the edit and the write-in over them
var cards: GridContainer  # tonight's cards still to play, three to a row
var played_chip: HoverButton  # ... the played ones, folded: "✓ Played: 2"
var pins_text: RichTextLabel  # "Pinned 1/3"
var pin_rows: Array = []  # ... a row each (HoverButton)
var camera_slot: VBoxContainer  # under the cards: the camera board goes in it (bar/camera_board.gd)
var sound_slot: VBoxContainer  # beside it: the soundboard goes in it (bar/soundboard.gd)
var bgm_slot: VBoxContainer  # across the bottom: the BGM picks go in it (bar/bgm_desk.gd)
var hover_seen: Callable  # (what): a desk hover card opened (NightStats.desk_hovered)
var room_height := 0.0  # how tall the tent gives the desk (its panel, frame and all: visit.gd _layout_panels)
var writing_box: PanelContainer
var writing_label: Label
var writing_text: LineEdit
var writing_problem: Label
var edit_box: PanelContainer  # the edit's popup (hidden till a big moment's up)
var edit_buttons: VBoxContainer
var edit_bar: ProgressBar
var edit_count: Label  # ... its seconds left
var edit_tween: Tween
var edit_pulse: Tween  # ... its frame pulsing while it's up
var edit_seconds := 0.0  # ... how long it's up for
var rec: Label  # "● REC" and who, in the stage's top corner
var camera_corner: HBoxContainer  # the camera's place in the top bar: REC (▶ 리플레이 was beside it till 8 Dec: it's on the desk's camera board now)


func _init(tonight: Night) -> void:
	night = tonight


# --- Building it -------------------------------------------------------------------------

## The desk's insides, in its panel (the right half under the tent), all on screen at once, never
## scrolling (29 Nov: "don't want to miss a cue"): a status strip across the top (who the camera's
## on, the cards to play and when the next is dealt); tonight's cards in a 3-wide grid, one line
## each (CARD_HEIGHT), the edit and the write-in floating over them when they're up (so nothing
## under them moves); the pins, a strip of their own under the cards (the edit and the write-in
## over them too); the camera board beside the soundboard, made alike; and the BGM picks across the bottom (8 Dec: docs/mockups/desk-camera.html). Every row is the
## same height whatever's in it, so nothing jumps as the night goes on.
func build(desk: PanelContainer) -> void:
	panel = desk
	panel.clip_contents = true  # (never past its panel: the fit test checks it never needs to)
	root = VBoxContainer.new()
	root.name = "PdDeskBox"
	root.add_theme_constant_override("separation", 6)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(root)
	text = RichTextLabel.new()  # the status strip: one line, cut off at the right rather than wrapping
	text.name = "PdDeskText"
	text.bbcode_enabled = true
	text.fit_content = false
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.scroll_active = false
	text.meta_underlined = false
	text.clip_contents = true
	text.custom_minimum_size = Vector2(0, STRIP_HEIGHT)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("normal_font_size", 16)
	text.add_theme_font_size_override("bold_font_size", 16)
	text.meta_clicked.connect(_on_link)
	root.add_child(text)
	leads_text = RichTextLabel.new()  # the leads: one line, the same as the strip
	leads_text.name = "PdLeads"
	leads_text.bbcode_enabled = true
	leads_text.fit_content = false
	leads_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	leads_text.scroll_active = false
	leads_text.meta_underlined = false
	leads_text.clip_contents = true
	leads_text.custom_minimum_size = Vector2(0, LEADS_HEIGHT)
	leads_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leads_text.add_theme_font_size_override("normal_font_size", 14)
	leads_text.add_theme_font_size_override("bold_font_size", 13)
	leads_text.meta_clicked.connect(_on_link)
	root.add_child(leads_text)
	card_area = MarginContainer.new()  # the cards, and the edit and the write-in over them (a MarginContainer stacks its children)
	card_area.name = "PdCardArea"
	card_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(card_area)
	var card_column := VBoxContainer.new()
	card_column.name = "PdCards"
	card_column.add_theme_constant_override("separation", 6)
	card_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_area.add_child(card_column)
	cards = GridContainer.new()
	cards.name = "PlantCards"
	cards.columns = CARD_COLUMNS
	cards.size_flags_vertical = Control.SIZE_FILL  # (three rows of CARD_HEIGHT; what the desk has left under them is the edit's and the write-in's)
	cards.add_theme_constant_override("h_separation", 8)
	cards.add_theme_constant_override("v_separation", 6)
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_column.add_child(cards)
	played_chip = HoverButton.new()  # the played cards, folded into one, in the grid's last place (eight cards at most, so the ninth's its)
	played_chip.name = "PlayedChip"
	played_chip.flat = true
	played_chip.focus_mode = Control.FOCUS_NONE
	played_chip.alignment = HORIZONTAL_ALIGNMENT_LEFT
	played_chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	played_chip.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	played_chip.add_theme_font_size_override("font_size", 15)
	played_chip.add_theme_color_override("font_color", Ktv.MUTED)
	played_chip.visible = false
	played_chip.shown.connect(func(): _hovered("played"))
	cards.add_child(played_chip)
	writing_box = PanelContainer.new()  # the write-in: over the cards' bottom rows, so the cards don't move
	writing_box.name = "PlantWriting"
	writing_box.visible = false
	writing_box.size_flags_vertical = Control.SIZE_SHRINK_END
	writing_box.mouse_filter = Control.MOUSE_FILTER_STOP
	writing_box.add_theme_stylebox_override("panel", _overlay_style(Ktv.ORANGE))
	card_area.add_child(writing_box)
	var writing_inside := VBoxContainer.new()
	writing_inside.add_theme_constant_override("separation", 6)
	writing_box.add_child(writing_inside)
	writing_label = Label.new()
	writing_label.name = "PlantWritingLabel"
	writing_label.clip_text = true
	writing_label.add_theme_color_override("font_color", Ktv.ORANGE)
	writing_inside.add_child(writing_label)
	writing_text = LineEdit.new()
	writing_text.name = "PlantWritingText"
	writing_text.text_submitted.connect(written)
	writing_text.gui_input.connect(writing_key)
	writing_inside.add_child(writing_text)
	var writing_row := HBoxContainer.new()
	writing_row.add_theme_constant_override("separation", 10)
	writing_inside.add_child(writing_row)
	var keep_button := Button.new()
	keep_button.name = "PlantWritingKeep"
	keep_button.text = "Keep it for later (Ctrl+Enter)"
	keep_button.focus_mode = Control.FOCUS_NONE
	keep_button.tooltip_text = Text.tip("Keep what you've written on the card: one click plays it later, when you choose (right-click the card to rewrite it).")
	keep_button.pressed.connect(func(): written(writing_text.text, true))
	writing_row.add_child(keep_button)
	writing_problem = Label.new()
	writing_problem.name = "PlantWritingProblem"
	writing_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # (a row of its own, the box's width: a wrapping label squeezed into a row stood a character wide and 1800px tall, 29 Nov)
	writing_problem.add_theme_font_size_override("font_size", 14)
	writing_inside.add_child(writing_problem)
	edit_box = PanelContainer.new()  # the edit: over the cards, framed in the camera's red and pulsing, so it can't be missed
	edit_box.name = "PdEdit"
	edit_box.visible = false
	edit_box.mouse_filter = Control.MOUSE_FILTER_STOP
	edit_box.tooltip_text = Text.tip(EDIT_MEANS)
	var frame := _overlay_style(CAMERA_RED)
	frame.bg_color = EDIT_BACK
	frame.set_border_width_all(3)
	edit_box.add_theme_stylebox_override("panel", frame)
	card_area.add_child(edit_box)
	var edit_inside := VBoxContainer.new()
	edit_inside.add_theme_constant_override("separation", 6)
	edit_inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edit_box.add_child(edit_inside)
	var edit_top := HBoxContainer.new()
	edit_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edit_inside.add_child(edit_top)
	var edit_label := Label.new()
	edit_label.name = "PdEditHeading"
	edit_label.text = "● THE EDIT: how does it air?"
	edit_label.add_theme_font_size_override("font_size", 22)
	edit_label.add_theme_color_override("font_color", CAMERA_RED)
	edit_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit_top.add_child(edit_label)
	var edit_hint := Label.new()
	edit_hint.name = "PdEditHint"
	edit_hint.text = "1, 2 or 3 (or click): time's up, the AI's pick airs  "
	edit_hint.add_theme_font_size_override("font_size", 14)
	edit_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	edit_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	edit_top.add_child(edit_hint)
	edit_count = Label.new()  # the seconds left, counting down
	edit_count.name = "PdEditCount"
	edit_count.add_theme_font_size_override("font_size", 22)
	edit_count.add_theme_color_override("font_color", Color.WHITE)
	edit_top.add_child(edit_count)
	edit_bar = ProgressBar.new()
	edit_bar.name = "PdEditBar"
	edit_bar.show_percentage = false
	edit_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edit_bar.custom_minimum_size = Vector2(0, 10)
	var fill := StyleBoxFlat.new()  # (the time left, in the camera's red)
	fill.bg_color = CAMERA_RED
	fill.set_corner_radius_all(3)
	edit_bar.add_theme_stylebox_override("fill", fill)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0, 0, 0, 0.5)
	track.set_corner_radius_all(3)
	edit_bar.add_theme_stylebox_override("background", track)
	edit_inside.add_child(edit_bar)
	edit_buttons = VBoxContainer.new()
	edit_buttons.name = "PdEditSpins"
	edit_buttons.add_theme_constant_override("separation", 6)
	edit_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edit_inside.add_child(edit_buttons)
	var sound_row := HBoxContainer.new()  # the camera board beside the soundboard, alike (8 Dec, the user: "sfx and vfx panels should look similar")
	sound_row.name = "PdSoundRow"
	sound_row.add_theme_constant_override("separation", 20)
	sound_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sound_row)
	camera_slot = VBoxContainer.new()  # (the camera board goes in it: bar/camera_board.gd)
	camera_slot.name = "PdCameraSlot"
	camera_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camera_slot.size_flags_stretch_ratio = 1.5  # (three to a row, to the soundboard's two)
	camera_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sound_row.add_child(camera_slot)
	sound_slot = VBoxContainer.new()  # (the soundboard goes in it: bar/soundboard.gd)
	sound_slot.name = "PdSoundSlot"
	sound_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sound_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sound_row.add_child(sound_slot)
	var pins_box := HBoxContainer.new()  # the pins, a strip of their own under the cards: "Pinned N/3", then the three
	pins_box.name = "PdPins"
	pins_box.add_theme_constant_override("separation", 8)
	pins_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_column.add_child(pins_box)  # (with the cards, under the edit and the write-in while they're up: the desk's worst case fits)
	pins_text = RichTextLabel.new()
	pins_text.name = "PdPinsText"
	pins_text.bbcode_enabled = true
	pins_text.fit_content = true
	pins_text.scroll_active = false
	pins_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	pins_text.clip_contents = true
	pins_text.add_theme_font_size_override("normal_font_size", 16)
	pins_text.add_theme_font_size_override("bold_font_size", 16)
	pins_text.custom_minimum_size = Vector2(PINS_HEADING, 0)
	pins_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pins_box.add_child(pins_text)
	for k in MAX_PINS:  # (a place for each, empty or not: the same whatever's pinned)
		var row := HoverButton.new()
		row.name = "Pin_%d" % k
		row.flat = true
		row.focus_mode = Control.FOCUS_NONE
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.clip_text = true
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_font_size_override("font_size", 15)
		row.pressed.connect(_pin_pressed.bind(k))
		row.shown.connect(func(): _hovered("pin"))
		pins_box.add_child(row)
		pin_rows.append(row)
	bgm_slot = VBoxContainer.new()  # (the BGM picks go in it, across the bottom: bar/bgm_desk.gd)
	bgm_slot.name = "PdBgmSlot"
	bgm_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bgm_slot)


## An overlay's look (the edit, the write-in): solid, framed in its colour.
static func _overlay_style(edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = HoverCard.GROUND
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 6
	return style


## How tall the desk needs to be, and how tall its panel lets it be (inside the frame): for the
## fit test and the night's notes.
func fit() -> Dictionary:
	var room := room_height if room_height > 0.0 else panel.size.y  # (the panel's own size grows to fit what's in it: the room it's given is the measure)
	var frame := panel.get_theme_stylebox("panel")
	if frame != null:
		room -= frame.get_minimum_size().y
	return {"needs": root.get_combined_minimum_size().y, "room": room}


## How the desk fits now, noted and counted (the most it's needed tonight): as the bar opens,
## and as the edit or a write-in comes up (when it's tallest).
func note_fit(when: String) -> void:
	if root == null or panel == null or not panel.is_inside_tree():
		return
	await panel.get_tree().process_frame  # (laid out first: a wrapping line before its width's known stands a character wide, and very tall)
	if not is_instance_valid(panel) or not panel.is_inside_tree():
		return
	if room_height > 0.0 and panel.size.y > room_height:
		panel.size.y = room_height  # (back to its room: a panel grows to fit what's in it, even for a frame, and never shrinks back by itself)
	var f := fit()
	var needs := float(f["needs"])
	var room := float(f["room"])
	night.stats.desk_fit(needs, room)
	DebugLog.say("PD", "the desk %s: needs %dpx of its %dpx%s" % [when, roundi(needs), roundi(room), "" if needs <= room else " (DOESN'T FIT: cut off at the bottom)"])


## A desk hover card opened (what: "card", "played", "pin", "bgm", "sfx"): counted tonight.
func _hovered(what: String) -> void:
	if hover_seen.is_valid():
		hover_seen.call(what)


## A pin's row clicked: let it go (as the old link did).
func _pin_pressed(k: int) -> void:
	if k < pins.size():
		_on_link("pin:%d" % int(pins[k]["id"]))


## A link clicked on the desk: a lead's ("lead:N") or the request's ("request"), the camera
## follows them; any other, the tent handles (a pinned line's: let it go).
func _on_link(meta: Variant) -> void:
	if crew_running:
		return
	var said := str(meta)
	if said.begins_with("lead:") or said == "request":
		var k := int(said.trim_prefix("lead:")) if said != "request" else -1
		var lead: Dictionary = request
		if k >= 0:
			lead = {}
			if k < leads.size():
				lead = leads[k]
		if not lead.is_empty() and follow.is_valid():
			follow.call(str(lead["who"]), k < 0)
		return
	if link.is_valid():
		link.call(meta)


## "● REC" in the top bar, after the bar's name (slot: ui/top_bar.gd's camera_slot); never hidden. (On the stage's corner till 5 Dec: the user, "they should be in the top bar".)
func build_rec(slot: Control) -> void:
	camera_corner = HBoxContainer.new()
	camera_corner.name = "CameraCorner"
	camera_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera_corner.add_theme_constant_override("separation", 12)
	slot.add_child(camera_corner)
	rec = Ktv.label("", 20, CAMERA_RED)
	rec.name = "CameraRec"
	rec.mouse_filter = Control.MOUSE_FILTER_PASS
	rec.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rec.visible = false
	camera_corner.add_child(rec)


# --- Tonight's hand --------------------------------------------------------------------------

## A new night's hand, from the cards' own dice (seed: the bar and the night), not last night's
## cards again; each card's variant picked as it's dealt. Anything left up from last night goes.
## hours: tonight's ({"open", "close"}: NightRules), for when the rest are dealt.
func deal(seed_text: String, tonight: Dictionary, last: Array, hours: Dictionary = {}) -> Array:
	if not edit.is_empty():
		air_edit(0)
	close_writing()
	dice.seed = hash(seed_text)
	hand = Plants.deal(dice, tonight, last)
	pack = Plants.pack(dice, tonight, last, hand)
	next_deal = float(Plants.first_deal(int(hours.get("open", 18 * 60))))
	last_deal = float(Plants.last_deal(int(hours.get("close", 27 * 60))))
	next_look = 0.0
	dealt_at = {}
	why = {}
	ahead = {}
	leads = []
	request = {}
	played = []
	picked = {}
	card_what = {}
	pins = []
	for card in hand:
		what_for(str(card))
	return hand


## The cards still to be played tonight.
func waiting() -> Array:
	return hand.filter(func(card): return not played.has(card))


## The night goes on (minutes: the clock; scene: what's happening, for Plants.situations, its
## names the guests'): a card now and then, and one because of what's happening. Returns what
## happened, for the notes and the stats: [{"card", "why" ("" for one off the pack),
## "skipped" ("full": the hand's full; "empty": the pack's run out)}].
func tick(minutes: float, scene: Dictionary) -> Array:
	clock = minutes
	var out: Array = []
	if minutes >= next_deal and minutes <= last_deal:
		next_deal = minutes + Plants.DEAL_EVERY
		if waiting().size() >= Plants.HAND_MAX:
			out.append({"card": "", "why": "", "skipped": "full"})
		else:
			var card := Plants.next_from(pack, dice)
			out.append({"card": card, "why": "", "skipped": "" if card != "" else "empty"})
			if card != "":
				_add(card, "")
	if minutes >= next_look and minutes <= last_deal:
		next_look = minutes + Plants.SITUATION_CHECK
		if why.size() < Plants.SITUATIONS_MAX:
			for found in Plants.situations(scene):
				var card := str(found["card"])
				if hand.has(card) or not Plants.CARDS.has(card):
					continue
				pack.erase(card)
				_add(card, str(found["why"]))
				var for_who: Variant = _guest_named(str(found["who"]))
				if for_who != null:
					picked[card] = for_who  # (it's for them, unless the camera says otherwise)
				out.append({"card": card, "why": str(found["why"]), "skipped": ""})
				break
	if not out.is_empty():
		refresh()
	return out


func _add(card: String, reason: String) -> void:
	hand.append(card)
	dealt_at[card] = clock
	if reason != "":
		why[card] = reason
	what_for(card)


func _guest_named(named: String) -> Variant:
	if named == "" or not guests.is_valid():
		return null
	for guest in guests.call():
		if str(guest.customer["name"]) == named:
			return guest
	return null


## What a card is tonight (its variant, picked once: "" for a card without them).
func what_for(card: String) -> String:
	if not card_what.has(card):
		card_what[card] = Plants.variant(card, dice)
	return str(card_what[card])


## Who a card happens to: [] for the tent's and nobody's; [someone] (whoever the camera's on,
## or someone the game picks and keeps to); a pair: [them, who they're chatting with].
func target(card: String) -> Array:
	var kind := str(Plants.CARDS[card]["for"])
	var here: Array = guests.call()
	if kind != "someone" and kind != "pair" or here.is_empty():
		return []
	var lone := bool(Plants.CARDS[card].get("alone", false))  # (a blind date: someone drinking alone)
	var fits := func(g): return here.has(g) and g.stay_left >= STAY_LEFT and (kind == "someone" or pair_partner.call(g) != null) and (not lone or not alone.is_valid() or alone.call(g))  # (not someone about to go)
	var who: Variant = camera.subject() if camera != null else null
	if who == null or not fits.call(who):
		who = picked.get(card)
		if who == null or not fits.call(who):
			var choices: Array = here.filter(func(g): return fits.call(g))
			if choices.is_empty():
				return []
			who = choices[dice.randi_range(0, choices.size() - 1)]
			picked[card] = who
	return [who] if kind == "someone" else [who, pair_partner.call(who)]


## What a write-in's PD is told before typing: "a text from her landlord" ("" if nothing).
func write_from(card: String, guest: Variant) -> String:
	var from := str(Plants.CARDS[card].get("write", {}).get("from", ""))
	if from == "":
		return ""
	return Plants.gendered(from.replace("{what}", what_for(card)), str(guest.customer.get("gender", "")) if guest != null else "")


## A card clicked: a write-in opens the box first (see written); any other's played. Not while
## the crew have the desk.
func press(card: String) -> void:
	if crew_running:
		return
	if Plants.is_write(card):
		if ahead.has(card) and can_play(card):  # (written ahead: one click and it happens)
			play(card, str(ahead[card]))
			return
		open_writing(card)
		return
	play(card)


## Whether a card can be played now: in the hand, not played yet, possible tonight, and (if
## it's for someone, or a pair) somebody here with time left for it.
func can_play(card: String) -> bool:
	if played.has(card) or not hand.has(card) or Plants.why_not(card, now.call()) != "":
		return false
	return not ["someone", "pair"].has(str(Plants.CARDS[card]["for"])) or not target(card).is_empty()


## Plays a card (text: what the PD wrote, for a write-in): the tent makes it happen, to
## whoever it's for. Not one already played, or one that can't be, now.
func play(card: String, typed: String = "") -> void:
	if not can_play(card):
		return
	var aimed := target(card)
	played.append(card)
	picked.erase(card)
	if ahead.has(card):
		if typed == str(ahead[card]):
			night.stats.record_hand("played_ahead")
		ahead.erase(card)
	happens.call(card, typed, aimed, what_for(card))
	refresh()


## What the PD's written for a write-in, kept to play later ("" if it's kept; otherwise why
## not: the same checks as playing it).
func keep(card: String, typed: String) -> String:
	if not hand.has(card) or played.has(card) or not Plants.is_write(card):
		return "Not a write-in in tonight's hand."
	var checked := Plants.check_written(card, typed)
	var problem := str(checked["problem"])
	if problem == "" and Talk.real_brand(str(checked["text"])) != "":
		problem = "No real brands on the show (the sponsor's the only one we plug)."
	if problem != "":
		return problem
	night.stats.record_hand("rewritten" if ahead.has(card) else "written_ahead")
	ahead[card] = str(checked["text"])
	refresh()
	return ""


# --- Pinning lines -----------------------------------------------------------------------------

## A line clicked in the transcript (line: {"id", "speaker", "text", "at"}): kept for the
## episode, or let go if it already was. A fourth pin drops the oldest. Returns what happened:
## {"pinned": the line} (and "dropped": the oldest, if one went), or {"unpinned": the line}.
func pin(line: Dictionary) -> Dictionary:
	for kept in pins:
		if int(kept["id"]) == int(line["id"]):
			pins.erase(kept)
			_count_pins()
			refresh()
			return {"unpinned": kept}
	pins.append(line.duplicate())
	var happened := {"pinned": line}
	night.stats.pins_made += 1
	if pins.size() > MAX_PINS:
		happened["dropped"] = pins.pop_front()
		night.stats.pins_dropped += 1
	_count_pins()
	refresh()
	return happened


func _count_pins() -> void:
	night.stats.pinned = pins.map(func(p): return {"speaker": str(p["speaker"]), "text": str(p["text"])})


# --- On the desk -----------------------------------------------------------------------------

## The desk: the status strip, the pins, and tonight's cards.
func refresh() -> void:
	if text == null:
		return
	var muted := Ktv.MUTED.to_html(false)
	var red := CAMERA_RED.to_html(false)
	var sep := "  [color=#%s]·[/color]  " % muted
	# One line, whatever's on it (a short name, a short link), so nothing under it moves as the
	# camera moves (29 Nov: "the deck's buttons bounce around").
	var t := "[color=#%s][b]%s[/b][/color]  " % [Ktv.ORANGE.to_html(false), Text.hint(PD_MEANS, "PD")]
	var camera_help := "Camera: click someone at the counter, the cat or the owner to follow them: their story gets the airtime. Click again to stop."
	if camera != null and camera.on_cat:
		var with: Variant = camera.subject()
		t += "[color=#%s]%s[/color] %s" % [red, Text.hint(camera_help, "● REC"), Text.esc(Text.shorten("%s, the cat%s" % [cat.call().get("name", ""),
			(", with %s" % Names.given_name(str(with.customer["name"]))) if with != null else ", on its own"], CAMERA_MOST))]
	elif camera != null and camera.on_owner:
		t += "[color=#%s]%s[/color] %s" % [red, Text.hint(camera_help, "● REC"), Text.esc(Text.shorten("%s, the owner" % (owner_called.call() if owner_called.is_valid() else "the owner"), CAMERA_MOST))]
	elif camera != null and camera.following != null:
		t += "[color=#%s]%s[/color] %s" % [red, Text.hint(camera_help, "● REC"), Text.esc(Text.shorten(str(camera.following.customer["name"]), CAMERA_MOST))]
	else:
		t += "[color=#%s]%s[/color]" % [muted, Text.hint(camera_help, "camera: not on anyone, click someone")]
	var coming := (" · next %s" % NightRules.clock_text(int(next_deal))) if next_deal <= last_deal else ""
	t += sep + "[color=#%s][b]%s[/b][/color] [color=#%s]%d to play%s[/color]" % [Ktv.ORANGE.to_html(false),
		Text.hint("Plant cards: play one, and see what comes of it. More are dealt as the night goes on.", "PLANTS"), muted, waiting().size(), coming]
	text.text = Glossary.explain_hangul(t)
	_refresh_leads()
	_refresh_pins()
	_refresh_cards()


## The leads' line: "LEADS", then the viewer's request (in the stream's style: a red ● LIVE on the
## phone, 💬 higher up), then each lead with its kind's tag; each a link (the camera follows them),
## its hover saying why. "nothing yet" when there are none.
func _refresh_leads() -> void:
	if leads_text == null:
		return
	var muted := Ktv.MUTED.to_html(false)
	var t := "[color=#%s][b]%s[/b][/color]  " % [Ktv.ORANGE.to_html(false), Text.hint(Leads.MEANS, "LEADS")]
	var parts: Array = []
	if not request.is_empty():
		var live := str(request["place"]) == "live"
		var tag := "● LIVE" if live else "💬"
		var tip := "%s (%s): %s asks for this. Follow it within %d seconds (the camera, or a card on them) and the viewers cheer at 3am. Click: the camera follows them." % [
			request["hangul"], request["english"], request["viewer"], int(Leads.FOLLOW_SECONDS)]
		parts.append("[url=request]%s[/url]" % Text.hint(tip, "[color=#%s][b]%s[/b][/color] [color=#%s]%s:[/color] %s" % [LIVE_RED.to_html(false), tag, muted, Text.esc(str(request["viewer"])),
			Text.esc(Text.shorten(str(request["text"]), REQUEST_MOST))]))
	for k in leads.size():
		var lead: Dictionary = leads[k]
		var kind: Dictionary = Leads.KINDS.get(str(lead["kind"]), {"tag": "LEAD", "colour": muted})
		var click := " Click: the camera follows them." if str(lead["who"]) != "" else ""
		parts.append("[url=lead:%d]%s[/url]" % [k, Text.hint(str(lead["why"]) + click, "[color=#%s][b]%s[/b][/color] %s" % [kind["colour"], kind["tag"], Text.esc(str(lead["words"]))])])
	if parts.is_empty():
		t += "[color=#%s]nothing yet: they come as the night does[/color]" % muted
	else:
		t += ("  [color=#%s]·[/color]  " % muted).join(PackedStringArray(parts))
	leads_text.text = Glossary.explain_hangul(t)


## The pins: "Pinned 1/3", then a row each (empty or not), the full line on its hover.
func _refresh_pins() -> void:
	if pins_text == null:
		return
	var muted := Ktv.MUTED.to_html(false)
	pins_text.text = "📌 [b]%s[/b] %d/%d%s" % [Text.hint("Click a line's 📌 in the transcript, or its speech bubble in the tent, to keep it for the episode: three a night, for \"Previously on…\" (a fourth drops the oldest). Click a pinned line here to let it go.", "Pinned"),
		pins.size(), MAX_PINS, ("  [color=#%s]📌 a line[/color]" % muted) if pins.is_empty() else ""]
	for k in pin_rows.size():
		var row: HoverButton = pin_rows[k]
		if k >= pins.size():
			row.text = "·"
			row.disabled = true
			row.set_card({})
			row.tooltip_text = ""
			continue
		var kept: Dictionary = pins[k]
		row.text = "%s: %s  ✕" % [Names.given_name(str(kept["speaker"])), Text.shorten(str(kept["text"]), PIN_MOST)]
		row.disabled = crew_running
		var rows := [["Who", str(kept["speaker"])]]
		if kept.has("at"):
			rows.append(["When", NightRules.clock_text(int(kept["at"]))])
		row.set_card({"title": "📌 Pinned for the episode", "subtitle": str(kept["text"]), "stripe": "pink", "rows": rows,
			"note": CREW_HAS_IT if crew_running else "Click to let it go. Three a night, for \"Previously on…\"."})


## Tonight's cards still to play, three to a row, greyed out while they can't be, each hover a
## card (what it does, who it's for, why it was dealt, why not); the played ones folded into one
## "✓ Played: N".
func _refresh_cards() -> void:
	if cards == null:
		return
	var live := waiting()
	var names := ",".join(PackedStringArray(live))
	if str(cards.get_meta("hand", "")) != names:
		cards.set_meta("hand", names)
		for old in cards.get_children():
			if old == played_chip:
				continue
			cards.remove_child(old)
			old.queue_free()
		for card in live:
			var button := HoverButton.new()
			button.name = "Plant_" + str(card)
			button.focus_mode = Control.FOCUS_NONE
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.clip_text = true
			button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.custom_minimum_size = Vector2(0, CARD_HEIGHT)  # (one line: its name; the rest's on its hover)
			button.add_theme_font_size_override("font_size", 17)
			button.pressed.connect(press.bind(str(card)))
			button.gui_input.connect(_card_clicked.bind(str(card)))
			button.shown.connect(func(): _hovered("card"))
			style_card(button, Plants.kind_of(str(card)))
			cards.add_child(button)
		for k in range(live.size(), Plants.HAND_MAX + Plants.SITUATIONS_MAX):  # (gaps to the grid's eight places: always three rows, so a card's the same size however many there are)
			var gap := Control.new()
			gap.name = "CardGap_%d" % k
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			gap.custom_minimum_size = Vector2(0, CARD_HEIGHT)
			cards.add_child(gap)
		cards.move_child(played_chip, -1)  # (always last)
	var right_now: Dictionary = now.call()
	for button in cards.get_children():
		if not str(button.name).begins_with("Plant_"):
			continue
		var card := str(button.name).trim_prefix("Plant_")
		var why_not := Plants.why_not(card, right_now)
		if why_not == "" and ["someone", "pair"].has(str(Plants.CARDS[card]["for"])) and target(card).is_empty():
			why_not = "Nobody at the counter with time left for it."
		var writable := Plants.is_write(card) and can_write(card)  # (a write-in can be written ahead, whenever)
		var fresh := dealt_at.has(card) and clock - float(dealt_at[card]) < NEW_MINUTES
		button.text = "%s%s%s" % [Plants.CARDS[card]["title"], written_mark(card), "  ✦ new" if fresh else ""]
		button.disabled = (why_not != "" and not writable) or crew_running
		(button as HoverButton).set_card(card_hover(card, why_not, writable))
	var done := played.filter(func(card): return hand.has(card))
	played_chip.visible = not done.is_empty()
	played_chip.text = "✓ Played: %d" % done.size()
	played_chip.set_card({"title": "Played tonight", "stripe": "orange",
		"rows": done.map(func(card): return [str(Plants.KINDS[Plants.kind_of(str(card))]["tag"]), str(Plants.CARDS[card]["title"])])})


## A write-in's mark after its title: "[…]" still to write (the extra step, on its face: 3 Dec,
## from the user's PLAN note), "✎" written ahead; nothing on any other card.
func written_mark(card: String) -> String:
	if ahead.has(card):
		return "  ✎"
	return "  […]" if Plants.is_write(card) else ""


## A card's hover card: its title, what kind it is, what it does, who it's for (or why not).
func card_hover(card: String, why_not: String, writable: bool) -> Dictionary:
	var kind := Plants.kind_of(card)
	var rows := [["Kind", str(Plants.KINDS[kind]["tag"])], ["Does", str(Plants.CARDS[card]["about"])]]
	if why.has(card):
		rows.append(["Dealt because", str(why[card])])
	var note := ""
	if why_not != "":
		note = why_not
	else:
		var aimed := target(card)
		var aim := aim_text(card)
		if aim != "":
			rows.append(["For", aim])
		var from := write_from(card, aimed[0] if not aimed.is_empty() else null)
		if from != "":
			rows.append(["From", from])
	if ahead.has(card):
		rows.append(["Written", "«%s»" % ahead[card]])
		note = (note + "\n" if note != "" else "") + "Click to play it; right-click to rewrite it."
	elif writable:
		note = (note + "\n" if note != "" else "") + "Click to write it: play it now, or keep it for later (Ctrl+Enter)."
	if crew_running:
		note = (note + "\n" if note != "" else "") + CREW_HAS_IT
	return {"title": str(Plants.CARDS[card]["title"]), "subtitle": str(Plants.KINDS[kind]["about"]), "stripe": KIND_STRIPES[kind], "rows": rows, "note": note}


## A card's look on the desk, by its kind: a thin stripe down its side in the kind's colour
## (the kind's name is on its hover).
static func style_card(button: Button, kind: String) -> void:
	var colour: Color = KIND_COLOURS[kind]
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Ktv.PANEL.lightened(0.12 if state == "hover" else (0.02 if state == "disabled" else 0.06))
		box.border_color = colour if state != "disabled" else colour.darkened(0.5)
		box.border_width_left = 4
		box.set_corner_radius_all(4)
		box.content_margin_left = 10
		box.content_margin_right = 8
		box.content_margin_top = 6
		box.content_margin_bottom = 6
		button.add_theme_stylebox_override(state, box)
	button.set_meta("kind", kind)


## Who a card would happen to, for its hover: "Kim Ji-ho (the camera's on them)".
func aim_text(card: String) -> String:
	var aimed := target(card)
	if aimed.is_empty():
		return ""
	var named := " and ".join(PackedStringArray(aimed.map(func(g): return str(g.customer["name"]))))
	var subject: Variant = camera.subject() if camera != null else null
	var on_camera: bool = subject == aimed[0]
	var leaving: bool = not on_camera and subject != null and guests.call().has(subject)
	return "%s (%s)" % [named, "the camera's on them" if on_camera else ("picked: whoever the camera's on is about to go" if leaving else "picked: follow someone with the camera to choose")]


# --- Writing a card ----------------------------------------------------------------------------

## A write-in card: the box on the desk opens (the night carries on while the PD types).
func open_writing(card: String) -> void:
	if writing_box == null or not can_write(card):
		return
	writing_card = card
	var write: Dictionary = Plants.CARDS[card]["write"]
	var aimed := target(card)
	var who: Variant = aimed[0] if not aimed.is_empty() else null
	var from := write_from(card, who)  # (who it's from, said before you type it)
	var for_who := ("for %s" % who.customer["name"]) if who != null else ""
	writing_label.text = "%s  (%s)" % [write["label"], ", ".join(PackedStringArray([from, for_who].filter(func(part): return part != "")))]
	writing_text.max_length = int(write["max"])
	writing_text.placeholder_text = "e.g. %s" % write["hint"]
	writing_text.text = str(ahead.get(card, ""))
	var not_now := Plants.why_not(card, now.call())
	if not_now == "" and target(card).is_empty() and ["someone", "pair"].has(str(Plants.CARDS[card]["for"])):
		not_now = "Nobody at the counter with time left for it."
	writing_problem.text = ("Enter to play it now, Ctrl+Enter to keep it for later, Esc to put it back." if not_now == ""
		else "Not now (%s): Enter keeps it for later, Esc puts it back." % not_now.trim_suffix("."))
	writing_problem.add_theme_color_override("font_color", Ktv.MUTED)
	writing_box.visible = true
	note_fit.call_deferred("with a write-in open")
	writing_text.grab_focus()


## Whether a write-in can be written (now, or ahead): in the hand, not played, the AI on, the PD at the desk.
func can_write(card: String) -> bool:
	return hand.has(card) and not played.has(card) and Plants.is_write(card) and not crew_running and bool(now.call().get("online", true))


## A right-click on a card written ahead: the box opens, to rewrite it.
func _card_clicked(event: InputEvent, card: String) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT and ahead.has(card) and can_write(card):
		open_writing(card)


func close_writing() -> void:
	writing_card = ""
	if writing_box != null:
		writing_box.visible = false
		writing_text.release_focus()


## Enter in the box: checked, then played (or why not, and the card stays in the hand). Kept
## for later instead (later: Ctrl+Enter, or the button), or when it can't be played right now.
func written(typed: String, later: bool = false) -> void:
	if writing_card == "":
		return
	var not_now := Plants.why_not(writing_card, now.call()) != "" or (target(writing_card).is_empty() and ["someone", "pair"].has(str(Plants.CARDS[writing_card]["for"])))
	if later or not_now:
		var problem_kept := keep(writing_card, typed)
		if problem_kept != "":
			writing_problem.text = problem_kept
			writing_problem.add_theme_color_override("font_color", CAMERA_RED)
			night.stats.written_refused += 1
			Ambience.screen("screen_refused", "a write-in refused")
			return
		Ambience.screen("screen_pin", "a write-in kept for later")
		close_writing()
		return
	var checked := Plants.check_written(writing_card, typed)
	var problem := str(checked["problem"])
	if problem == "" and Talk.real_brand(str(checked["text"])) != "":
		problem = "No real brands on the show (the sponsor's the only one we plug)."
	if problem == "" and Plants.why_not(writing_card, now.call()) != "":
		problem = Plants.why_not(writing_card, now.call())
	if problem == "" and target(writing_card).is_empty():
		problem = "Nobody at the counter with time left for it."
	if problem != "":
		writing_problem.text = problem
		writing_problem.add_theme_color_override("font_color", CAMERA_RED)
		night.stats.written_refused += 1
		Ambience.screen("screen_refused", "a write-in refused")
		return
	var card := writing_card
	close_writing()
	play(card, str(checked["text"]))


## Esc in the box puts the card back (and doesn't open Options).
func writing_key(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		close_writing()
		writing_text.accept_event()
	elif key != null and key.pressed and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER) and key.ctrl_pressed:
		writing_text.accept_event()
		written(writing_text.text, true)


# --- The edit ------------------------------------------------------------------------------------

## The edit, on the desk: a big moment's spins as buttons (1, 2, 3), a bar running down, and
## whichever's picked (or the AI's, when time's up) goes out.
func offer_edit(spins: Array, reply: Dictionary, lines: Array, names: Array, roll: float) -> void:
	if not edit.is_empty():
		air_edit(0)  # (an earlier one still up: the AI's goes out, and this one takes its place)
	edit = {"spins": spins, "reply": reply, "lines": lines, "names": names, "roll": roll}
	night.stats.edits_offered += 1
	night.stats.edit_log.append({"spins": spins.duplicate(true), "aired": 0})
	for old in edit_buttons.get_children():
		edit_buttons.remove_child(old)
		old.queue_free()
	for k in spins.size():
		var spin: Dictionary = spins[k]
		var data: Dictionary = Captions.REACTIONS[str(spin["mood"])]
		var button := Button.new()
		button.name = "Edit_%d" % (k + 1)
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text = "%d   %s   %s" % [k + 1, str(spin["mood"]).to_upper(), spin["caption"]]
		button.clip_text = true  # (one line each, a long caption cut short: the desk never grows, 29 Nov; the whole caption's on its hover)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.custom_minimum_size = Vector2(0, 34)
		button.add_theme_font_size_override("font_size", 18)
		var colour := Color(str(data["colour"]))
		button.add_theme_color_override("font_color", colour)
		button.add_theme_color_override("font_hover_color", colour.lightened(0.3))
		button.add_theme_color_override("font_pressed_color", Color.WHITE)
		button.add_theme_stylebox_override("normal", _spin_style(colour, 0.35))
		button.add_theme_stylebox_override("hover", _spin_style(colour, 0.6))
		button.add_theme_stylebox_override("pressed", _spin_style(colour, 0.9))
		button.add_theme_stylebox_override("disabled", _spin_style(colour, 0.2))
		button.tooltip_text = Text.tip("«%s»\n%s%s: %s" % [spin["caption"], "The AI's pick, " if k == 0 else "", str(spin["mood"]), data["means"]])
		button.pressed.connect(func():
			if not crew_running:
				air_edit(k))
		button.disabled = crew_running
		edit_buttons.add_child(button)
	edit_box.visible = true
	note_fit.call_deferred("with the edit up")
	var seconds := Draw.scaled(Captions.EDIT_SECONDS)
	edit_seconds = seconds
	_edit_left(1.0)
	edit_tween = edit_bar.create_tween()
	edit_tween.tween_method(_edit_left, 1.0, 0.0, seconds)
	edit_box.self_modulate = Color.WHITE
	edit_pulse = edit_box.create_tween().set_loops()  # (the frame pulsing: your eye goes to it)
	edit_pulse.tween_property(edit_box, "self_modulate", Color(1, 1, 1, 0.55), 0.35)
	edit_pulse.tween_property(edit_box, "self_modulate", Color.WHITE, 0.35)
	DebugLog.say("Edit", "up for %s, %.1fs: %s" % [str(reply.get("who", "?")), seconds, " · ".join(PackedStringArray(spins.map(func(sp): return "%s «%s»" % [sp["mood"], sp["caption"]])))])
	var token: Dictionary = edit
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = maxf(seconds, 0.001)
	timer.timeout.connect(timer.queue_free)
	timer.timeout.connect(func():
		if edit == token:
			air_edit(0, true))  # (time's up: the AI's own)
	panel.add_child(timer)
	timer.start()


## Whether the edit's up (so 1, 2 and 3 pick its spin).
func edit_up() -> bool:
	return not edit.is_empty()


## The time left on the edit (1: all of it, 0: none): the bar and the seconds.
func _edit_left(left: float) -> void:
	edit_bar.value = left * 100.0
	edit_count.text = "%ds" % ceili(left * edit_seconds)


## A spin's button: a dark ground with a stripe down its left in the mood's colour (brighter as
## it's hovered and pressed).
static func _spin_style(colour: Color, strength: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(colour, strength * 0.35)
	style.border_color = colour
	style.border_width_left = 6
	style.set_corner_radius_all(4)
	style.content_margin_left = 14
	style.content_margin_right = 10
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


## The PD picked spin k (0: the AI's own, or time ran out: timed_out): it goes out.
func air_edit(k: int, timed_out: bool = false) -> void:
	if edit.is_empty():
		return
	var pending := edit
	edit = {}
	edit_box.visible = false
	if edit_tween != null:
		edit_tween.kill()
	if edit_pulse != null:
		edit_pulse.kill()
	var spins: Array = pending["spins"]
	k = clampi(k, 0, spins.size() - 1)
	if timed_out:
		night.stats.edits_missed += 1
	if not night.stats.edit_log.is_empty():
		night.stats.edit_log[-1]["aired"] = k
		night.stats.edit_log[-1]["missed"] = timed_out
	DebugLog.say("Edit", "%s: %s «%s»" % ["time ran out, the AI's goes out" if timed_out else "spin %d picked" % (k + 1), spins[k]["mood"], spins[k]["caption"]])
	if k > 0:
		var change := "%s→%s" % [spins[0]["mood"], spins[k]["mood"]]
		night.stats.edits_made[change] = int(night.stats.edits_made.get(change, 0)) + 1
	airs.call(k, spins, pending["reply"], pending["lines"], pending["names"], float(pending["roll"]))


# --- The camera on screen ------------------------------------------------------------------------

## The corner's "● REC" and who ("" hides it), with its hover.
func show_rec(who: String, tip: String) -> void:
	if rec == null:
		return
	rec.text = "● REC  %s" % who if who != "" else "● REC"  # (always up: the show's always rolling, 5 Dec)
	rec.visible = true
	rec.tooltip_text = tip if tip != "" else Text.tip("The show's camera is on the wide shot: click someone to follow them.")


## The camera's viewfinder: corner marks round whoever it's on (round their body, clear of the
## speech bubbles over their heads).
static func viewfinder(node: Control, frame: Rect2) -> void:
	if not is_instance_valid(node) or node.get_node_or_null("CameraBadge") != null:
		return
	var marks := Control.new()
	marks.name = "CameraBadge"
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var arm := 14.0
	var thick := 3.0
	for corner in [frame.position, Vector2(frame.end.x, frame.position.y), Vector2(frame.position.x, frame.end.y), frame.end]:
		var right: bool = corner.x > frame.position.x
		var down: bool = corner.y > frame.position.y
		var across := ColorRect.new()
		across.color = CAMERA_RED
		across.mouse_filter = Control.MOUSE_FILTER_IGNORE
		across.size = Vector2(arm, thick)
		across.position = Vector2(corner.x - (arm if right else 0.0), corner.y - (thick if down else 0.0))
		marks.add_child(across)
		var upright := ColorRect.new()
		upright.color = CAMERA_RED
		upright.mouse_filter = Control.MOUSE_FILTER_IGNORE
		upright.size = Vector2(thick, arm)
		upright.position = Vector2(corner.x - (thick if right else 0.0), corner.y - (arm if down else 0.0))
		marks.add_child(upright)
	node.add_child(marks)


## Takes the viewfinder off a node.
static func viewfinder_off(node: Variant) -> void:
	if not is_instance_valid(node):
		return
	var marks: Node = node.get_node_or_null("CameraBadge")
	if marks != null:
		node.remove_child(marks)  # (gone now, not at the frame's end: following again at once draws it again)
		marks.queue_free()


