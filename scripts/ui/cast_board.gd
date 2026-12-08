extends Control
## The cast board on the loading screen while a new bar's made (docs/mockups/making-a-bar.html):
## each thing made (rules/cast_cards.gd's card) slammed in over the tent with the stamp's sound and
## 출연 확정, held HOLD seconds, then shrunk onto its slot along the bottom; cards that come at once
## queue, each still given its HOLD. Once the board's waited IDLE seconds with nothing new (the
## owner's casting photos, about a minute), the cards come up again one by one, slower (출연진 소개 ·
## MEET THE CAST), till something new comes. A slot hovered shows its card again. visit.gd puts it
## on the loading screen (new bars only) and hands each card over (reveal). Counted (counts).

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const CastCards = preload("res://scripts/rules/cast_cards.gd")
const PeopleArt = preload("res://scripts/ui/people_art.gd")
const Art = preload("res://scripts/ui/art.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

const CARD_SIZE := Vector2(800, 440)
const CARD_AT := Vector2(560, 330)  # (over the tent, under the title)
const SLOT_SIZE := Vector2(142, 112)
const SLOTS_AT := Vector2(64, 590)  # (a grid left of the tent, its roof at x 558, ending above the status band at 960: a row over its counter looked off; 8 Dec, the user)
const SLOT_COLUMNS := 3
const SLOTS_AREA := Rect2(SLOTS_AT, Vector2(3 * 142 + 2 * 10, 3 * 112 + 2 * 10))  # (the loading screen keeps its captions off it: keep_clear)
const SLOT_GAP := 10.0
const WAITING_GROUND := Color(0.08, 0.075, 0.165, 0.94)  # an empty slot's (the filled ones are the panels' own)
const SLAM := 0.22  # seconds the card takes to land
const SHRINK := 0.4  # ...and to shrink onto its slot

var hold := 3.0  # seconds a new card's held
var again_hold := 4.0  # ...and one come up again (meet the cast)
var idle := 8.0  # seconds with nothing new before the cast's met again
var counts := {}  # "revealed", "again", "hovered", "queued_most"
var slots: Array = []  # CastCards.SLOTS' kinds this bar will have
var cards: Array = []  # the card in each slot, {} till it's made

var _queue: Array = []
var _showing: Control  # the big card up now
var _showing_slot := -1
var _left := 0.0  # seconds before it goes
var _quiet := 0.0  # seconds with nothing new
var _again := -1  # the slot last met again
var _hovering: Control  # a slot's card shown on hover
var _row: GridContainer


func _ready() -> void:
	name = "CastBoard"
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The board's slots (rules/cast_cards.gd slots_for): drawn empty, dashed, till each is made.
func set_slots(kinds: Array) -> void:
	slots = kinds.duplicate()
	cards = []
	for _k in slots:
		cards.append({})
	if _row != null:
		remove_child(_row)  # (first: the new one's named CastSlots too)
		_row.queue_free()
	var grid := GridContainer.new()
	grid.columns = SLOT_COLUMNS
	grid.add_theme_constant_override("h_separation", int(SLOT_GAP))
	grid.add_theme_constant_override("v_separation", int(SLOT_GAP))
	_row = grid
	_row.name = "CastSlots"
	_row.position = SLOTS_AT
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_row)
	for k in slots.size():
		_row.add_child(_slot_view(k))


## A card made (CastCards'): into the first empty slot of its kind, revealed in turn.
func reveal(card: Dictionary) -> void:
	var k := _free_slot(str(card.get("slot", "")))
	if k < 0:
		return
	cards[k] = card
	_queue.append(k)
	counts["queued_most"] = maxi(int(counts.get("queued_most", 0)), _queue.size())
	_quiet = 0.0
	_again = -1
	if _showing != null and _showing_slot >= 0 and str(_showing.get_meta("why", "")) == "again":
		_left = minf(_left, 0.2)  # (a new one cuts meeting the cast short)


## The bar's opening (visit.gd _end_loading): the slots stop catching the mouse, and a card shown
## on hover goes. The loading screen lets clicks through to the bar under it as it goes on air
## and fades, and the slots, left of the tent, sit over the left panel (8 Dec: a click on the
## stats panel's PEOPLE landed on a slot).
func stand_down() -> void:
	if _row != null:
		for slot in _row.get_children():
			(slot as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_instance_valid(_hovering):
		_hovering.queue_free()
	_hovering = null


## Whether a card's up, or waiting (the tests).
func busy() -> bool:
	return _showing != null or not _queue.is_empty()


func _free_slot(kind: String) -> int:
	for k in slots.size():
		if str(slots[k]) == kind and (cards[k] as Dictionary).is_empty():
			return k
	return -1


func _process(delta: float) -> void:
	if _showing != null:
		_left -= delta
		if _left <= 0.0:
			_put_away()
		return
	if not _queue.is_empty():
		_show(_queue.pop_front(), "new")
		return
	_quiet += delta
	if _quiet >= idle:
		var made: Array = range(slots.size()).filter(func(k): return not (cards[k] as Dictionary).is_empty())
		if made.size() >= 2:
			var next: int = made[0]
			for k in made:
				if k > _again:
					next = k
					break
			_again = next
			_quiet = idle - 1.5  # (a breath between them)
			_show(next, "again")


## Slot k's card slammed in over the tent (why: "new", with the stamp; "again", meeting the cast).
func _show(k: int, why: String) -> void:
	var card: Dictionary = cards[k]
	var view := card_view(card, why == "again")
	view.set_meta("why", why)
	add_child(view)
	_showing = view
	_showing_slot = k
	_left = hold if why == "new" else again_hold
	view.pivot_offset = CARD_SIZE / 2.0
	view.scale = Vector2(1.5, 1.5)
	view.modulate.a = 0.0
	var tween := view.create_tween().set_parallel(true)
	tween.tween_property(view, "scale", Vector2.ONE, SLAM).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(view, "modulate:a", 1.0, SLAM * 0.6)
	if why == "new":
		counts["revealed"] = int(counts.get("revealed", 0)) + 1
		Ambience.screen("screen_stamp", "a cast card", SLAM)  # (as it lands)
		DebugLog.say("Opening", "the cast board: %s revealed (%s)" % [card["slot"], card["name"]])
	else:
		counts["again"] = int(counts.get("again", 0)) + 1


## The card up now shrunk onto its slot; the slot filled in (a new one's) as it lands.
func _put_away() -> void:
	var view := _showing
	var k := _showing_slot
	_showing = null
	_showing_slot = -1
	if not is_instance_valid(view):
		return
	var slot: Control = null
	if _row != null and k < _row.get_child_count():
		slot = _row.get_child(k) as Control
	var tween := view.create_tween().set_parallel(true)
	if slot != null and str(view.get_meta("why", "")) == "new":
		var to := slot.global_position - global_position + SLOT_SIZE / 2.0 - CARD_SIZE / 2.0
		tween.tween_property(view, "position", to, SHRINK).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(view, "scale", Vector2(SLOT_SIZE.x / CARD_SIZE.x, SLOT_SIZE.y / CARD_SIZE.y), SHRINK)
		tween.tween_property(view, "rotation", 0.0, SHRINK)
	tween.tween_property(view, "modulate:a", 0.0, SHRINK)
	tween.chain().tween_callback(func():
		if is_instance_valid(view):
			view.queue_free()
		if slot != null and is_instance_valid(slot):
			_fill(slot, k))


# --- Drawing ---------------------------------------------------------------------------------------

## A card drawn big (CARD_SIZE): its 공개! tag (or 출연진 소개 · MEET THE CAST, met again), its
## picture (the person as in the tent, the cat, the photo, or big words), its name and Hangul, its
## facts, its line, and the 출연 확정 stamp.
func card_view(card: Dictionary, again: bool = false) -> Control:
	var view := Control.new()
	view.name = "CastCard"
	view.size = CARD_SIZE
	view.position = CARD_AT
	view.rotation = deg_to_rad(-1.5)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := Panel.new()
	back.size = CARD_SIZE
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Ktv.PANEL
	style.border_color = Ktv.YELLOW
	style.set_border_width_all(4)
	style.set_corner_radius_all(14)
	style.shadow_color = Color(0, 0, 0, 0.4)
	style.shadow_size = 2
	style.shadow_offset = Vector2(10, 12)
	back.add_theme_stylebox_override("panel", style)
	view.add_child(back)
	# the tag, slapped on the corner
	var tag := PanelContainer.new()
	tag.name = "CastTag"
	tag.position = Vector2(-10, 22)
	tag.rotation = deg_to_rad(-3)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_style := StyleBoxFlat.new()
	tag_style.bg_color = Ktv.MINT if again else Ktv.PINK
	tag_style.border_color = Ktv.INK
	tag_style.set_border_width_all(3)
	tag_style.content_margin_left = 30
	tag_style.content_margin_right = 22
	tag_style.content_margin_top = 6
	tag_style.content_margin_bottom = 6
	tag.add_theme_stylebox_override("panel", tag_style)
	var tag_text := Label.new()
	tag_text.text = ("출연진 소개 · MEET THE CAST" if again else "%s  %s" % [card["tag"], card["tag_en"]])
	tag_text.tooltip_text = Text.tip("출연진 소개 (churyeonjin sogae): meeting the cast" if again else _tag_meaning(str(card["tag"])))
	tag_text.mouse_filter = Control.MOUSE_FILTER_PASS
	tag_text.add_theme_font_size_override("font_size", 32)
	tag_text.add_theme_color_override("font_color", Ktv.INK)
	tag.add_child(tag_text)
	view.add_child(tag)
	_picture(view, card)
	# the words, right of the picture
	var words := VBoxContainer.new()
	words.name = "CastWords"
	words.position = Vector2(300, 120)
	words.size = Vector2(CARD_SIZE.x - 340, 300)
	words.add_theme_constant_override("separation", 10)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(words)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 14)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_child(name_row)
	name_row.add_child(_label("CastName", str(card["name"]), 44, Ktv.CREAM))
	if str(card.get("hangul", "")) != "" and str(card["slot"]) != "sign":
		var hangul := _label("CastHangul", str(card["hangul"]), 30, Ktv.YELLOW)
		hangul.tooltip_text = Text.tip("%s: %s, in Hangul" % [card["hangul"], card["name"]])
		hangul.mouse_filter = Control.MOUSE_FILTER_PASS
		name_row.add_child(hangul)
	if str(card.get("facts", "")) != "":
		words.add_child(_label("CastFacts", str(card["facts"]), 18, Ktv.MINT, true))
	if str(card.get("line", "")) != "":
		var line := _label("CastLine", str(card["line"]), 24, Ktv.LIGHT, true)
		words.add_child(line)
	if str(card.get("extra", "")) != "":
		words.add_child(_label("CastExtra", str(card["extra"]), 20, Ktv.MUTED, true))
	# the stamp, as it lands
	if not again:
		var stamp := _label("CastStamp", "출연 확정 · BOOKED", 16, Ktv.PINK)
		stamp.tooltip_text = Text.tip("출연 확정 (churyeon hwakjeong): booked for the show")
		stamp.position = Vector2(CARD_SIZE.x - 250, 36)
		stamp.rotation = deg_to_rad(-8)
		var stamp_style := StyleBoxFlat.new()
		stamp_style.bg_color = Color(0, 0, 0, 0)
		stamp_style.border_color = Ktv.PINK
		stamp_style.set_border_width_all(3)
		stamp_style.set_corner_radius_all(6)
		stamp_style.content_margin_left = 10
		stamp_style.content_margin_right = 10
		stamp_style.content_margin_top = 2
		stamp_style.content_margin_bottom = 2
		stamp.add_theme_stylebox_override("normal", stamp_style)
		view.add_child(stamp)
	return view


static func _tag_meaning(tag: String) -> String:
	var meanings := {"사장님 공개!": "sajangnim gonggae!: the boss revealed", "간판 공개!": "ganpan gonggae!: the sign revealed",
		"고양이 공개!": "goyangi gonggae!: the cat revealed", "메뉴 공개!": "menyu gonggae!: the menu revealed",
		"단골 공개!": "dangol gonggae!: the regular revealed", "프로필 공개!": "peuropil gonggae!: the profile photo revealed"}
	return "%s (%s)" % [tag, meanings.get(tag, "")]


## trims: a slot's, cut with … at its width (set before the text: a label measures its text as
## it's given it, and kept that whole width after, cutting nothing; 8 Dec's stills).
func _label(label_name: String, text: String, font_size: int, colour: Color, wraps: bool = false, trims: bool = false) -> Label:
	var label := Label.new()
	label.name = label_name
	if trims:
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	if wraps:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(CARD_SIZE.x - 340, 0)
	return label


## The card's picture, left: the person (as in the tent), the cat, the photo, or its big words.
func _picture(view: Control, card: Dictionary) -> void:
	var picture: Texture2D = null
	if card.get("texture") is Texture2D:
		picture = card["texture"]
	elif card.get("look") is Dictionary and not (card["look"] as Dictionary).is_empty():
		picture = PeopleArt.texture(card["look"], "front")
	elif str(card.get("coat", "")) != "" and Art.has("cat/%s_sit" % card["coat"]):
		picture = Art.texture("cat/%s_sit" % card["coat"])
	if picture != null:
		var shown := TextureRect.new()
		shown.name = "CastPicture"
		shown.texture = picture
		shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		shown.position = Vector2(40, 100)
		shown.size = Vector2(230, 310)
		shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view.add_child(shown)
	elif str(card.get("big", "")) != "":
		var big := _label("CastBig", str(card["big"]), 52 if not str(card["big"]).contains("\n") else 26, Color("ff9a4f"))
		big.position = Vector2(30, 120)
		big.size = Vector2(250, 280)
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if str(card["slot"]) == "sign" and str(card.get("hangul", "")) != "":
			big.tooltip_text = Text.tip("%s: %s, in Hangul" % [card["hangul"], card["name"]])
			big.mouse_filter = Control.MOUSE_FILTER_PASS
		view.add_child(big)


## Slot k on the board: dashed and waiting (섭외 중…), or filled (_fill).
func _slot_view(k: int) -> Control:
	var slot := Panel.new()
	slot.name = "CastSlot%d" % k
	slot.custom_minimum_size = SLOT_SIZE
	slot.size = SLOT_SIZE
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	slot.clip_contents = true  # (nothing written past its edge: a long menu line or job showed outside it; 8 Dec)
	slot.mouse_entered.connect(_hover.bind(k, true))
	slot.mouse_exited.connect(_hover.bind(k, false))
	var style := StyleBoxFlat.new()
	style.bg_color = WAITING_GROUND  # (solid: the row's over the tent's counter, which showed through; 8 Dec, the user)
	style.border_color = Color("4a4770")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	slot.add_theme_stylebox_override("panel", style)
	var kind := str(slots[k])
	var tags: Array = CastCards.TAGS.get(kind, ["", "", "", ""])
	var tag := _label("SlotTag", "%s · %s" % [tags[2], tags[3]], 11, Ktv.MUTED)
	tag.position = Vector2(6, 2)
	slot.add_child(tag)
	var waiting := _label("SlotWaiting", "?\n섭외 중… casting", 12, Ktv.MUTED)
	waiting.tooltip_text = Text.tip("섭외 중 (seobwe jung): casting, being booked")
	waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	waiting.position = Vector2(0, 34)
	waiting.size = Vector2(SLOT_SIZE.x, 60)
	slot.add_child(waiting)
	return slot


## Slot k filled with its card, small: its tag on a yellow band, its picture or big words, its
## name and short line.
func _fill(slot: Control, k: int) -> void:
	var card: Dictionary = cards[k]
	for child in slot.get_children():
		slot.remove_child(child)
		child.queue_free()
	var style := StyleBoxFlat.new()
	style.bg_color = Ktv.PANEL
	style.border_color = Color("3a3760")
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	slot.add_theme_stylebox_override("panel", style)
	var band := ColorRect.new()
	band.color = Ktv.YELLOW
	band.position = Vector2(2, 2)
	band.size = Vector2(SLOT_SIZE.x - 4, 16)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(band)
	var tag := _label("SlotTag", "%s · %s" % [card["slot_tag"], card["slot_en"]], 11, Ktv.INK)
	tag.position = Vector2(6, 1)
	slot.add_child(tag)
	var picture: Texture2D = null
	if card.get("texture") is Texture2D:
		picture = card["texture"]
	elif card.get("look") is Dictionary and not (card["look"] as Dictionary).is_empty():
		picture = PeopleArt.texture(card["look"], "front")
	elif str(card.get("coat", "")) != "" and Art.has("cat/%s_sit" % card["coat"]):
		picture = Art.texture("cat/%s_sit" % card["coat"])
	if picture != null:
		var shown := TextureRect.new()
		shown.texture = picture
		shown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		shown.position = Vector2(0, 20)
		shown.size = Vector2(SLOT_SIZE.x, 50)
		shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(shown)
	elif str(card.get("big", "")) != "":
		var big := _label("SlotBig", str(card["big"]), 20 if not str(card["big"]).contains("\n") else 11, Color("ff9a4f"), false, true)  # (trimmed with …: hovered, the card has it all)
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		big.position = Vector2(0, 22)
		big.size = Vector2(SLOT_SIZE.x, 46)
		slot.add_child(big)
	var name_label := _label("SlotName", str(card["name"]), 13, Ktv.CREAM, false, true)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.position = Vector2(4, 72)
	name_label.size = Vector2(SLOT_SIZE.x - 8, 18)
	slot.add_child(name_label)
	var short := _label("SlotShort", str(card.get("short", "")), 11, Ktv.MUTED, false, true)
	short.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	short.position = Vector2(4, 90)
	short.size = Vector2(SLOT_SIZE.x - 8, 16)
	slot.add_child(short)


## A slot hovered: its card shown again, big, while the mouse is on it (a card being revealed
## stays up instead).
func _hover(k: int, on: bool) -> void:
	if is_instance_valid(_hovering):
		_hovering.queue_free()
	_hovering = null
	if not on or (cards[k] as Dictionary).is_empty() or _showing != null:
		return
	counts["hovered"] = int(counts.get("hovered", 0)) + 1
	_hovering = card_view(cards[k], false)
	_hovering.name = "CastHover"
	add_child(_hovering)

