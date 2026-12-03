extends Node
## "Let the crew run it": autoplay in the game (see autoplay.gd). The top bar's badge while the
## crew are running it (which night of how many; a click to stop), the menu's row to start it
## (for how many nights) or stop it, and the question Stop asks: finish tonight and hand the bar
## back, or hand it over there and then; and the same question quitting asks while they're
## running it (3 Dec: quitting just quit, and could end a long run by accident). visit.gd does
## what's asked (start_asked, stop_chosen, quit_chosen) and says how things are (show_state);
## this only draws and asks. Every hover here is a card (3 Dec: as the top bar's and the desk's).

const Text = preload("res://scripts/rules/text.gd")
const Autoplay = preload("res://scripts/autoplay.gd")
const HoverButton = preload("res://scripts/ui/hover_button.gd")
const HoverCard = preload("res://scripts/ui/hover_card.gd")

signal start_asked(nights: int)
signal stop_chosen(how: String)  # "after_tonight" or "now"
signal quit_chosen(how: String)  # "quit_after_tonight" or "quit_now"
signal hover_seen(what: String)  # a hover card opened: "badge" (the top bar's) or "row" (the menu's)

const STOP_AFTER := "after_tonight"
const STOP_NOW := "now"
const QUIT_AFTER := "quit_after_tonight"
const QUIT_NOW := "quit_now"
const STRIPE := "mint"  # (the badge's colour)
## What the crew do, and what waits for you: the rows on the badge's and the menu row's cards.
const ABOUT_ROWS := [
	["They run", "the owner as ever, and the PD's desk (cards, the camera, pins, the edit), stepping in to cut the episode, and opening the next night"],
	["You can", "watch as long as you like: the transcript, the side panel and the hovers all work"],
	["Waits", "anything that would change the run (closing the bar, the desk, opening the next night, reading pauses), until you stop them"],
]


## A SpinBox whose hover is a card (as HoverButton's), for the menu row's nights.
class HoverSpin extends SpinBox:
	signal shown
	var card := {}

	func set_card(new_card: Dictionary) -> void:
		card = new_card
		var words := Text.tip(Text.card_text(card))
		if words != tooltip_text:
			tooltip_text = words

	func _make_custom_tooltip(_for_text: String) -> Object:
		if card.is_empty():
			return null
		shown.emit()
		return HoverCard.build(card)


var badge: HoverButton  # the top bar's, while they're running it
var row: HBoxContainer  # the menu's
var label: HoverCard
var nights_box: HoverSpin
var start_button: HoverButton
var stop_button: HoverButton
var dialog: AcceptDialog
var quit_dialog: AcceptDialog  # quitting while they're running it (started from the menu)
var _quit_after_button: Button  # ...its Quit after tonight (not there between nights)
var _last := false  # stopping after tonight


## The badge (into the top bar, after its first item) and the menu's row (into the menu's column,
## after its first row).
func build(top_bar: Control, menu_column: Control, badge_style: StyleBox) -> void:
	badge = HoverButton.new()
	badge.name = "CrewBadge"
	badge.flat = false
	badge.focus_mode = Control.FOCUS_NONE
	badge.add_theme_color_override("font_color", Color.BLACK)
	badge.add_theme_color_override("font_hover_color", Color.BLACK)
	for state in ["normal", "hover", "pressed"]:
		badge.add_theme_stylebox_override(state, badge_style)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	badge.visible = false
	badge.pressed.connect(ask_stop)
	badge.shown.connect(func(): hover_seen.emit("badge"))
	top_bar.add_child(badge)
	top_bar.move_child(badge, mini(1, top_bar.get_child_count() - 1))

	row = HBoxContainer.new()
	row.name = "CrewRow"
	row.add_theme_constant_override("separation", 12)
	menu_column.add_child(row)
	menu_column.move_child(row, mini(1, menu_column.get_child_count() - 1))
	label = HoverCard.new()
	label.name = "CrewLabel"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.set_card(about_card("Let the crew run it", "The crew run the show for you, for as many nights as you say.", ""))
	label.shown.connect(func(): hover_seen.emit("row"))
	row.add_child(label)
	nights_box = HoverSpin.new()
	nights_box.name = "CrewNights"
	nights_box.min_value = 1
	nights_box.max_value = Autoplay.MOST_NIGHTS
	nights_box.value = Autoplay.MENU_NIGHTS
	nights_box.suffix = "nights"
	nights_box.custom_minimum_size = Vector2(140, 0)
	nights_box.set_card({"title": "Nights", "subtitle": "How many nights the crew run it for.", "stripe": STRIPE,
		"rows": [["Most", "%d nights" % Autoplay.MOST_NIGHTS]], "note": "Tonight, if it's open, is the first; on the summary page, the next."})
	nights_box.shown.connect(func(): hover_seen.emit("row"))
	row.add_child(nights_box)
	start_button = HoverButton.new()
	start_button.name = "CrewStart"
	start_button.text = "Start"
	start_button.custom_minimum_size = Vector2(100, 40)
	start_button.pressed.connect(func(): start_asked.emit(int(nights_box.value)))
	start_button.shown.connect(func(): hover_seen.emit("row"))
	row.add_child(start_button)
	stop_button = HoverButton.new()
	stop_button.name = "CrewStop"
	stop_button.text = "Stop…"
	stop_button.custom_minimum_size = Vector2(100, 40)
	stop_button.set_card({"title": "Stop the crew", "subtitle": "It asks how first.", "stripe": STRIPE,
		"rows": [["After tonight", "the night's played out and written up, then the bar's yours"], ["Now", "tonight's yours from here"]]})
	stop_button.pressed.connect(ask_stop)
	stop_button.shown.connect(func(): hover_seen.emit("row"))
	row.add_child(stop_button)

	dialog = AcceptDialog.new()
	dialog.name = "CrewStopDialog"
	dialog.title = "Stop the crew?"
	dialog.dialog_text = "The crew are running it. Stop them after tonight (the night's played out and written up, then the bar's yours), or now (tonight's yours from here)?"
	dialog.dialog_autowrap = true
	dialog.min_size = Vector2i(560, 0)
	dialog.ok_button_text = "Keep going"
	dialog.add_button("Stop after tonight", false, STOP_AFTER)
	dialog.add_button("Stop now: I'll take over", false, STOP_NOW)
	dialog.custom_action.connect(choose)
	add_child(dialog)

	quit_dialog = AcceptDialog.new()  # (as the stop question: the same buttons, in the same order)
	quit_dialog.name = "CrewQuitDialog"
	quit_dialog.title = "Quit while the crew run it?"
	quit_dialog.dialog_autowrap = true
	quit_dialog.min_size = Vector2i(560, 0)
	quit_dialog.ok_button_text = "Keep going"
	_quit_after_button = quit_dialog.add_button("Quit after tonight", false, QUIT_AFTER)
	quit_dialog.add_button("Quit now", false, QUIT_NOW)
	quit_dialog.custom_action.connect(choose_quit)
	add_child(quit_dialog)


## How things are: running (and which night: "night 3 of 10"; last: it stops after tonight);
## otherwise whether it can be started now, and if not, why.
func show_state(running: bool, progress: String, last: bool, can_start: bool, why_not: String = "") -> void:
	_last = last
	badge.visible = running
	badge.text = "▶ %s · %s" % ["CREW RUNNING" if not last else "CREW'S LAST NIGHT", progress.to_upper()]
	badge.set_card(about_card("The crew are running it", (progress.left(1).to_upper() + progress.substr(1)) + ".", "They stop after tonight." if last else "Click to stop them."))
	label.text = ("▶ The crew are running it: %s%s" % [progress, " (stopping after tonight)" if last else ""]) if running else "▶ Let the crew run it"
	nights_box.visible = not running
	start_button.visible = not running
	start_button.disabled = not can_start
	start_button.set_card({"title": "Start", "subtitle": "The crew take over for %d night%s." % [int(nights_box.value), "" if int(nights_box.value) == 1 else "s"],
		"stripe": STRIPE, "rows": [], "note": "" if can_start else why_not})
	stop_button.visible = running


## Stop asks first (the badge, the menu's Stop…, or closing the bar while they're running it).
func ask_stop() -> void:
	if badge.visible and dialog != null:
		dialog.popup_centered()


## A choice in the stop question (STOP_AFTER or STOP_NOW; anything else: keep going).
func choose(how: StringName) -> void:
	if dialog != null:
		dialog.hide()
	if str(how) in [STOP_AFTER, STOP_NOW]:
		stop_chosen.emit(str(how))


## The badge's and the menu row's card: what the crew do, and what waits for you.
static func about_card(title: String, subtitle: String, note: String) -> Dictionary:
	return {"title": title, "subtitle": subtitle, "stripe": STRIPE, "rows": ABOUT_ROWS.duplicate(true), "note": note}


## Quitting while they're running it asks first, as Stop does: quit after tonight (the night
## played out and written up, then the game quits; tonight: whether there's one still to finish),
## quit now, or keep going.
func ask_quit(tonight: bool) -> void:
	_quit_after_button.visible = tonight
	quit_dialog.dialog_text = ("The crew are running it. Quit after tonight (the night's played out and written up, then the game quits), or now (the bar's saved, but tonight won't count)?"
		if tonight else "The crew are running it, between nights. Quit now (the bar's saved; the run stops here)?")
	quit_dialog.popup_centered()


## A choice in the quit question (QUIT_AFTER or QUIT_NOW; anything else: keep going).
func choose_quit(how: StringName) -> void:
	if quit_dialog != null:
		quit_dialog.hide()
	quit_chosen.emit(str(how) if str(how) in [QUIT_AFTER, QUIT_NOW] else "")
