extends VBoxContainer
## All bars, in the title screen's Your bars panel grown big (8 Dec, the user: "a way to go into
## the full view to see more details and delete old saves", then "when you click on all bars can
## it resize the your bars area bigger, rather than popping up"): every saved bar, last played
## first, each with all its details on two lines (details: its name and meaning; the owner,
## nights, visits, regulars and when it was last played; where the show's got to and where it's
## been), the row opening it, 📖 Diary reading the owner's diary, and Delete asking again first
## ("Sure?": one stray click never loses a bar). Scrolls when they don't all fit. Esc closes it
## (group "esc_closes": the menu leaves Esc to it), as does the panel's ◂ Back (title.gd). The
## title screen's five latest use short(), day() and card() for their buttons and hovers.

signal open_bar(id: String)  # a bar's row clicked
signal read_diary(bar: Dictionary)  # its 📖 Diary
signal closed  # Esc: back to the five latest

const SaveStore = preload("res://scripts/save/save_store.gd")
const ShowSeasons = preload("res://scripts/rules/show_seasons.gd")
const Ladder = preload("res://scripts/rules/ladder.gd")
const Channels = preload("res://scripts/rules/channels.gd")
const Text = preload("res://scripts/rules/text.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const HoverCard = preload("res://scripts/ui/hover_card.gd")

const CONFIRM_SECONDS := 4.0  # a Delete's "Sure?" lasts this long
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const CREWS := "the crew's"  # (a bar the crew made or ran: autoplay, until it's opened by hand)

var list: VBoxContainer  # the bars, a row each
var heading_note: Label  # "8 bars, last played first..."
var _confirming := ""  # the bar whose Delete has been clicked once, and how long it's still asking
var _confirm_left := 0.0


func _ready() -> void:
	name = "AllBars"
	add_to_group("esc_closes")
	add_theme_constant_override("separation", 8)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	heading_note = Ktv.label("", 15, Ktv.MUTED)
	add_child(heading_note)
	var scroll := ScrollContainer.new()
	scroll.name = "AllBarsScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	list = VBoxContainer.new()
	list.name = "BarList"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	fill()


func _process(delta: float) -> void:
	if _confirming != "":
		_confirm_left -= delta
		if _confirm_left <= 0.0:
			_confirming = ""
			fill()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE and is_visible_in_tree():
		get_viewport().set_input_as_handled()  # (first: closing takes it out of the tree)
		close()


func close() -> void:
	closed.emit()


## Every bar, last played first: its row, 📖 Diary if it has one, Delete.
func fill() -> void:
	if list == null:
		return
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var bars := SaveStore.list_bars()
	heading_note.text = "%d %s, last played first. Click one to open it." % [bars.size(), "bar" if bars.size() == 1 else "bars"]
	if bars.is_empty():
		heading_note.text = "No bars yet."
	for i in bars.size():
		var bar: Dictionary = bars[i]
		var id := str(bar["id"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		list.add_child(row)
		var open := Button.new()
		open.name = "Bar%d" % i
		open.alignment = HORIZONTAL_ALIGNMENT_LEFT
		open.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		open.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		open.custom_minimum_size = Vector2(0, 84)
		open.add_theme_font_size_override("font_size", 17)
		open.text = details(bar)
		open.tooltip_text = Text.tip("Open %s and carry on." % bar.get("name", "it"))
		open.pressed.connect(func(): open_bar.emit(id))
		row.add_child(open)
		var side := VBoxContainer.new()
		side.add_theme_constant_override("separation", 6)
		side.custom_minimum_size = Vector2(130, 0)
		row.add_child(side)
		var diary := Button.new()
		diary.name = "Diary%d" % i
		diary.text = "📖 Diary"
		diary.size_flags_vertical = Control.SIZE_EXPAND_FILL
		diary.disabled = Array(bar.get("diary", [])).is_empty()
		diary.tooltip_text = Text.tip("No diary yet: the owner writes one at the end of each night." if diary.disabled else "Read the owner's diary.")
		diary.pressed.connect(func(): read_diary.emit(bar))
		side.add_child(diary)
		var delete := Button.new()
		delete.name = "Delete%d" % i
		delete.text = "Sure?" if _confirming == id else "Delete"
		delete.size_flags_vertical = Control.SIZE_EXPAND_FILL
		delete.tooltip_text = Text.tip("Click again to delete this bar for good." if _confirming == id else "Delete this bar (you'll be asked to click again).")
		if _confirming == id:
			delete.add_theme_color_override("font_color", Ktv.ORANGE)
		delete.pressed.connect(_on_delete.bind(id))
		side.add_child(delete)


func _on_delete(id: String) -> void:
	if _confirming == id:
		SaveStore.delete_bar(id)
		DebugLog.say("Title", "deleted %s" % id)
		_confirming = ""
	else:
		_confirming = id
		_confirm_left = CONFIRM_SECONDS
	fill()


## A bar's full details, on two lines: "Golmok Pocha  (Alley Tent)  · the crew's", then "Kim
## Sung-ho (Ajusshi)  ·  3 nights, 34 visits, 2 regulars  ·  last played 6 Dec 2026, 21:13", then
## where the show's got to and where it's been.
static func details(bar: Dictionary) -> String:
	var owner_data: Dictionary = bar.get("owner", {})
	var nights := int(bar.get("nights", 0))
	var visits := int(bar.get("visits", 0))
	var regulars := Array(bar.get("regulars", [])).size()
	var text := "%s  (%s)%s\n%s (%s)  ·  %d %s, %d %s, %d %s  ·  last played %s" % [bar.get("name", "?"), bar.get("name_meaning", ""),
		("  ·  " + CREWS) if bool(bar.get("autoplay", false)) else "",
		owner_data.get("name", "?"), owner_data.get("title", ""),
		nights, "night" if nights == 1 else "nights", visits, "visit" if visits == 1 else "visits", regulars, "regular" if regulars == 1 else "regulars",
		when(int(bar.get("last_played", 0)))]
	var show_line := season_text(bar)
	if show_line != "":
		text += "\n" + show_line
	return text


## Where the show's got to ("Season 2 on a phone stream, 3 of 8 aired"), and where it's been
## ("before: ..."); "" for a bar with no show yet.
static func season_text(bar: Dictionary) -> String:
	if not bar.has("show"):
		return ""
	var aired: Dictionary = bar["show"]
	var channel: Dictionary = aired.get("channel", {})
	var on := str(Ladder.rung(ShowSeasons.rung_of(aired))["name"])
	if str(channel.get("rung", "")) == ShowSeasons.rung_of(aired):
		on += " (%s)" % channel.get("english", "")  # (the channel it's booked on)
	var text := "Season %d on %s, %d of %d aired" % [int(aired.get("season", 1)), on, int(aired.get("aired", 0)), ShowSeasons.episodes(aired)]
	if Channels.before_text(aired) != "":
		text += "  ·  " + Channels.before_text(aired)
	return text


## A bar on the title screen's short list: its name, and its owner under it.
static func short(bar: Dictionary) -> String:
	var owner_data: Dictionary = bar.get("owner", {})
	return "%s\n%s (%s)" % [bar.get("name", "?"), owner_data.get("name", "?"), owner_data.get("title", "")]


## The day it was last played, short, for beside it on the short list: "today", or "6 Dec".
static func day(unix: int, now: int = -1) -> String:
	if unix <= 0:
		return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var then := Time.get_datetime_dict_from_unix_time(unix + bias)
	var today := Time.get_datetime_dict_from_unix_time((now if now >= 0 else int(Time.get_unix_time_from_system())) + bias)
	if then["year"] == today["year"] and then["month"] == today["month"] and then["day"] == today["day"]:
		return "today"
	return "%d %s" % [then["day"], MONTHS[then["month"] - 1]]


## The hover card for a bar on the short list: the rest of its details.
static func card(bar: Dictionary) -> Dictionary:
	var owner_data: Dictionary = bar.get("owner", {})
	var nights := int(bar.get("nights", 0))
	var visits := int(bar.get("visits", 0))
	var regulars := Array(bar.get("regulars", [])).size()
	var rows := [["Owner", "%s (%s)" % [owner_data.get("name", "?"), owner_data.get("title", "")]],
		["So far", "%d %s, %d %s, %d %s" % [nights, "night" if nights == 1 else "nights", visits, "visit" if visits == 1 else "visits", regulars, "regular" if regulars == 1 else "regulars"]],
		["Last played", when(int(bar.get("last_played", 0)))]]
	if season_text(bar) != "":
		rows.append(["The show", season_text(bar)])
	return {"title": str(bar.get("name", "?")), "subtitle": str(bar.get("name_meaning", "")) + ("  ·  " + CREWS + " (autoplay)" if bool(bar.get("autoplay", false)) else ""),
		"stripe": "orange", "rows": rows, "note": "Click to open it and carry on."}


## A unix time as "13 Nov 2026, 23:40" in local time.
static func when(unix: int) -> String:
	if unix <= 0:
		return "never"
	var bias_minutes: int = Time.get_time_zone_from_system().get("bias", 0)
	var d := Time.get_datetime_dict_from_unix_time(unix + bias_minutes * 60)
	return "%d %s %d, %02d:%02d" % [d["day"], MONTHS[d["month"] - 1], d["year"], d["hour"], d["minute"]]
