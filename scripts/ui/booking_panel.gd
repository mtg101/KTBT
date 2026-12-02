extends VBoxContainer
## Booking a guest (섭외: rules/guests.gd), as a panel's contents: the same on the edit suite (for
## the coming night, before it opens) and the production meeting (a new bar's first night, so
## only a star). A heading, one drop-down (nobody; the regulars, those likely in anyway marked;
## the show's stars; your own star), a line saying what happens, and, for your own star, a name,
## what they're famous for and who they are, written in (checked as the edit suite's write-ins).
## Nobody's picked to start with: booking's the PD's to do. A star once every Guests.STAR_EVERY
## nights: until then they're in the list but greyed out, and the line says when.

const Guests = preload("res://scripts/rules/guests.gd")
const Text = preload("res://scripts/rules/text.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")

signal changed

var menu: OptionButton
var own_name: LineEdit
var own_famous: LineEdit
var own_gender: OptionButton
var _keys: Array = []  # each item's key: "" (nobody), "regular:<id>", "star:<id>", "own", or "-" (a heading)
var _names: Dictionary = {}  # "regular:<id>" -> their name
var _own_row: VBoxContainer
var _note: Label
var _star_wait := ""
var _width := 380.0


## Fills it in: offer is what can be booked ({"regulars": [{"id", "name", "due"}], "stars",
## "star_wait"}: visit.gd _booking_offer); width, the panel's inside; heading_size, as its screen's.
func build(offer: Dictionary, width: float, heading_size: int = 24) -> void:
	name = "BookingPanel"
	_width = width
	_star_wait = str(offer.get("star_wait", ""))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)
	var heading := Ktv.label("BOOKING A GUEST · 섭외", heading_size, Ktv.ORANGE)
	heading.name = "BookingHeading"
	heading.mouse_filter = Control.MOUSE_FILTER_STOP
	heading.tooltip_text = Text.tip(Glossary.hangul_tip("섭외"))
	add_child(heading)
	menu = OptionButton.new()
	menu.name = "BookingWho"
	menu.focus_mode = Control.FOCUS_NONE
	menu.fit_to_longest_item = false
	menu.clip_text = true
	menu.custom_minimum_size = Vector2(width, 0)
	menu.add_theme_font_size_override("font_size", 17)
	_add_item("Nobody: whoever the night brings", "")
	var regulars: Array = offer.get("regulars", [])
	if not regulars.is_empty():
		_heading_item("A regular you'd like back")
		for regular in regulars:
			var key := "regular:%s" % str(regular["id"])
			_names[key] = str(regular["name"])
			_add_item("%s%s" % [regular["name"], "  · likely in anyway" if bool(regular.get("due", false)) else ""], key)
	_heading_item("A star's cameo (특별출연), in disguise")
	for one in offer.get("stars", Guests.STARS):
		_add_item("★ %s, %s" % [one["name"], one["famous_for"]], "star:%s" % str(one["id"]), _star_wait != "")
		menu.set_item_tooltip(menu.item_count - 1, "%s: %s. %s" % [one["name"], one["famous_for"], one["speech_style"]])
	_add_item("★ Your own star…", "own", _star_wait != "")
	menu.select(0)
	menu.item_selected.connect(func(_k): _picked())
	add_child(menu)
	_own_row = VBoxContainer.new()
	_own_row.name = "OwnStar"
	_own_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_own_row.add_theme_constant_override("separation", 6)
	var first := HBoxContainer.new()  # (their name, and who they are, side by side)
	first.add_theme_constant_override("separation", 8)
	first.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_own_row.add_child(first)
	own_name = _box("OwnStarName", "Their name", Guests.NAME_MOST, first)
	own_name.custom_minimum_size.x = 0
	own_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	own_gender = OptionButton.new()
	own_gender.name = "OwnStarGender"
	own_gender.focus_mode = Control.FOCUS_NONE
	own_gender.add_theme_font_size_override("font_size", 16)
	for gender in Guests.GENDERS:
		own_gender.add_item(str(Guests.GENDERS[gender]))
	own_gender.select(1)  # (a woman, to start with)
	own_gender.item_selected.connect(func(_k): changed.emit())
	first.add_child(own_gender)
	own_famous = _box("OwnStarFamous", "What they're famous for", Guests.FAMOUS_MOST, _own_row)
	_own_row.visible = false
	add_child(_own_row)
	_note = Ktv.label("", 16, Ktv.MUTED)
	_note.name = "BookingNote"
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(width, 0)
	add_child(_note)
	_picked()


func _add_item(text: String, key: String, disabled: bool = false) -> void:
	menu.add_item(text)
	_keys.append(key)
	if disabled:
		menu.set_item_disabled(menu.item_count - 1, true)


func _heading_item(text: String) -> void:
	menu.add_separator(text)
	_keys.append("-")


func _box(box_name: String, placeholder: String, most: int, row: Container) -> LineEdit:
	var typed := LineEdit.new()
	typed.name = box_name
	typed.placeholder_text = placeholder
	typed.max_length = most
	typed.custom_minimum_size = Vector2(_width, 0)
	typed.add_theme_font_size_override("font_size", 17)
	typed.text_changed.connect(func(_text): changed.emit())
	row.add_child(typed)
	return typed


## What's picked: its key ("" nobody, "regular:<id>", "star:<id>", "own").
func picked() -> String:
	var k := menu.selected
	return str(_keys[k]) if k >= 0 and k < _keys.size() and str(_keys[k]) != "-" else ""


## Picks one by its key, as the PD would (false if it's not there, or a star's not allowed yet).
func pick(key: String) -> bool:
	var k := _keys.find(key)
	if k < 0 or menu.is_item_disabled(k):
		return false
	menu.select(k)
	_picked()
	return true


## Shows a booking already made (Guests' {"kind", ...}), as it was picked.
func show_booking(made: Dictionary) -> void:
	match str(made.get("kind", "")):
		"regular":
			pick("regular:%s" % str(made.get("id", "")))
		"star":
			var one: Dictionary = made.get("star", {})
			if str(one.get("id", "")) == "own":
				write_star(str(one.get("name", "")), str(one.get("famous_for", "")), str(one.get("gender", "woman")))
			else:
				pick("star:%s" % str(one.get("id", "")))


## Writes in their own star (and picks it), as the PD would.
func write_star(star_name: String, famous_for: String, gender: String) -> bool:
	if not pick("own"):
		return false
	own_name.text = star_name
	own_famous.text = famous_for
	own_gender.select(maxi(0, Guests.GENDERS.keys().find(gender)))
	changed.emit()
	return true


func _picked() -> void:
	var key := picked()
	_own_row.visible = key == "own"
	if key == "":
		_note.text = "Nobody booked: the night brings who it brings." + ((" " + _star_wait) if _star_wait != "" else "")
	elif key.begins_with("regular:"):
		_note.text = "The PD rings %s: they'll come in during the busier part of the night." % _names.get(key, "them")
	else:
		_note.text = "In a cap and mask, in the busier part of the night; partway through, someone clocks them. A star once every %d nights." % Guests.STAR_EVERY
	changed.emit()


## The booking as picked: {"booking": {} (nobody) or {"kind": "regular", "id", "name"} or
## {"kind": "star", "star"}, "problem": "" or what's wrong with a written-in star}.
func value() -> Dictionary:
	var key := picked()
	if key == "":
		return {"booking": {}, "problem": ""}
	if key.begins_with("regular:"):
		return {"booking": {"kind": "regular", "id": key.trim_prefix("regular:"), "name": str(_names.get(key, ""))}, "problem": ""}
	if key == "own":
		var gender: String = Guests.GENDERS.keys()[clampi(own_gender.selected, 0, Guests.GENDERS.size() - 1)]
		var checked := Guests.own_star(own_name.text, own_famous.text, gender)
		if str(checked["problem"]) != "":
			return {"booking": {}, "problem": "Booking a guest: " + str(checked["problem"])}
		return {"booking": {"kind": "star", "star": checked["star"]}, "problem": ""}
	return {"booking": {"kind": "star", "star": Guests.star(key.trim_prefix("star:"))}, "problem": ""}


## In a few words, for the call sheet: "Nobody", "Kim Ji-ho", "★ Bang Ok-sun", "★ your own".
func short_words() -> String:
	var key := picked()
	if key == "":
		return "Nobody"
	if key.begins_with("regular:"):
		return str(_names.get(key, "a regular"))
	if key == "own":
		return "★ " + (own_name.text.strip_edges() if own_name.text.strip_edges() != "" else "your own")
	return "★ " + str(Guests.star(key.trim_prefix("star:")).get("name", ""))
