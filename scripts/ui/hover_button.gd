extends Button
## A button whose hover is a card (ui/hover_card.gd's look), for the PD's desk: the plant cards,
## the pins, the BGM picks and the soundboard (29 Nov: the desk's hovers had grown past the plain
## tooltip, as the top bar's had). set_card puts a card on it (Text.card_text's format); its
## tooltip_text is the same card in plain words, so a hover still opens and the tests and the
## crew can read it. With no card, the plain tooltip. Each card opened says so (shown: counted
## in the night's stats, NightStats.desk_hovered).

signal shown

const HoverCard = preload("res://scripts/ui/hover_card.gd")
const Text = preload("res://scripts/rules/text.gd")

var card := {}  # what's on its hover ({}: the plain tooltip)


## Put a card on it (only its tooltip_text changes when it's the same: the desk refreshes often).
func set_card(new_card: Dictionary) -> void:
	card = new_card
	var words := Text.tip(Text.card_text(card))
	if words != tooltip_text:
		tooltip_text = words


func _make_custom_tooltip(_for_text: String) -> Object:
	if card.is_empty():
		return null  # (the plain tooltip)
	shown.emit()
	return HoverCard.build(card)
