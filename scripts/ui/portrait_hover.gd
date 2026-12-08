extends Control
## The invisible area over a person on stage (visit.gd: a customer's or the owner's "Hover"),
## whose tooltip shows their portrait beside the words (PLAN.md, "Portraits"): the face from the
## library, repainted onto their own colours (people_art.gd portrait()), its pixels SCALE times
## over, never smoothed. Without a portrait, the plain tooltip as before.
## With a card (set_card: their facts as a hover card, ui/hover_card.gd's look, 29 Nov), the card
## sits beside the face instead of the words (or on its own, with no face); its tooltip_text is the
## same card in plain words, for the tests, the crew and the REC corner.

signal shown  # (each time the tooltip with their face opens: counted in the night's stats)
signal card_shown  # (each time their card opens: counted too, NightStats portraits "cards")

const HoverCard = preload("res://scripts/ui/hover_card.gd")
const Text = preload("res://scripts/rules/text.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")

const SCALE := 2  # the portrait's 64 x 80 pixels at 128 x 160: bigger than the people on stage

var portrait: Texture2D = null
var picked_for := {}  # the look visit.gd picked it for (once a look: picked again only if it changes, a new owner on "Try again")
var picked_how := ""  # how it was picked ("matched", "fallback", "none"): visit.gd counts it again in a new night's stats
var picked_key := ""  # which portrait it is ("w_20s_long"), for the captions' mood faces ("" for none)
var card := {}  # their facts as a card (Text.card_text's format; {}: the words as they are)


## Put a card on it (only its tooltip_text changes when it's the same: hovers are refreshed often).
func set_card(new_card: Dictionary) -> void:
	card = new_card
	var words := Text.tip(Text.card_text(card))
	if words != tooltip_text:
		tooltip_text = words


func _make_custom_tooltip(for_text: String) -> Object:
	if not card.is_empty():
		return _with_card()
	if portrait == null or for_text == "":
		return null  # (the plain tooltip)
	var row := _row()  # (their face beside a card of the hover's words: every hover's a card, 8 Dec)
	var words := HoverCard.build(HoverCard.from_words("", for_text))
	words.name = "Words"
	row.tree_entered.connect(func(): HoverCard.solid_ground(row, Ktv.ORANGE))
	row.add_child(words)
	shown.emit()
	return row


## Their card, beside their face if they have one (the card's own solid ground round both).
func _with_card() -> Control:
	var drawn := HoverCard.build(card)
	card_shown.emit()
	if portrait == null:
		return drawn
	var row := _row()
	var edge: Color = HoverCard.STRIPES.get(str(card.get("stripe", "")), Ktv.MUTED)  # (the card's own ground is for a card straight in the panel: here the row is)
	row.tree_entered.connect(func(): HoverCard.solid_ground(row, edge))
	row.add_child(drawn)
	shown.emit()
	return row


## A row with their face first (the portrait's pixels SCALE times over, never smoothed).
func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "PortraitTip"
	row.add_theme_constant_override("separation", 10)
	var face := TextureRect.new()
	face.name = "Portrait"
	face.texture = portrait
	face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_SCALE
	face.custom_minimum_size = Vector2(portrait.get_size() * SCALE)
	face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(face)
	return row
