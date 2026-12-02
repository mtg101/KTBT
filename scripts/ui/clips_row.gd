extends VBoxContainer
## Tonight's clips (클립) under the 3am diary page (rules/pin_cut.gd; the mockup's
## docs/mockups/3am-clips.html): one a pin kept, the short cuts the channel puts out online,
## each a card with its speaker's face, its length, the line and its views; the most watched
## lit. Each card's hover says what it was and why it did as well as it did. None: hidden.

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const PinCut = preload("res://scripts/rules/pin_cut.gd")
const Names = preload("res://scripts/rules/names.gd")
const RED := Color("e0413a")

const CARD := Vector2(250, 104)
const FACE := Vector2(48, 60)

var _cards: HBoxContainer
var _shown: Array = []


func _init() -> void:
	name = "ClipsRow"
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(head)
	var title := Ktv.label("TONIGHT'S 클립 · CLIPS", 18, Ktv.ORANGE)
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.tooltip_text = Text.tip("클립 (keullip): clips, the short cuts a show puts out online. Each of your pins kept went out as one.")
	head.add_child(title)
	head.add_child(Ktv.label("your pins, put out by the channel", 14, Ktv.MUTED))
	_cards = HBoxContainer.new()
	_cards.name = "ClipCards"
	_cards.add_theme_constant_override("separation", 15)
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cards)
	visible = false


## Shows an entry's clips (PinCut.clips'); picture: a Callable, someone's full name -> their
## face (a Texture2D) or null. None: the row hidden.
func show_clips(clips: Array, picture: Callable) -> void:
	for card in _cards.get_children():
		_cards.remove_child(card)
		card.queue_free()
	_shown = clips.duplicate(true)
	for clip in clips:
		_cards.add_child(_card(clip, picture.call(str(clip.get("speaker", "")))))


## Whether there are clips to show.
func has_clips() -> bool:
	return not _shown.is_empty()


## The clips shown, for the tests.
func shown() -> Array:
	return _shown


func _card(clip: Dictionary, face: Variant) -> PanelContainer:
	var best := bool(clip.get("best", false))
	var card := PanelContainer.new()
	card.name = "Clip"
	card.custom_minimum_size = CARD
	card.tooltip_text = Text.tip(PinCut.clip_tip(clip))
	var style := StyleBoxFlat.new()
	style.bg_color = Ktv.PANEL
	style.border_color = Ktv.PINK if best else Color("3a3760")
	style.set_border_width_all(2 if best else 1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var thumb := Control.new()  # (the face, with ▶ and the clip's length over it)
	thumb.custom_minimum_size = FACE + Vector2(0, 20)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(thumb)
	var back := ColorRect.new()
	back.color = Ktv.NIGHT_BOTTOM
	back.size = thumb.custom_minimum_size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.add_child(back)
	if face is Texture2D:
		var picture := TextureRect.new()
		picture.texture = face
		picture.size = FACE
		picture.position = Vector2(0, 20)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.add_child(picture)
	var play := Ktv.label("▶ " + PinCut.length_text(clip), 11, Ktv.CREAM)
	play.add_theme_stylebox_override("normal", Ktv.pill(RED, 3, 0, 4, false))
	thumb.add_child(play)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 4)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	var said := Ktv.label("%s: «%s»" % [Names.given_name(str(clip.get("speaker", ""))), Text.shorten(str(clip.get("text", "")), 54)], 14, Ktv.LIGHT)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.custom_minimum_size = Vector2(CARD.x - FACE.x - 36, 0)
	said.size_flags_vertical = Control.SIZE_EXPAND_FILL
	words.add_child(said)
	var views := Ktv.label(("★ %s · MOST WATCHED" % PinCut.views_text(clip).to_upper()) if best else PinCut.views_text(clip).to_upper(), 12, Ktv.PINK if best else Ktv.MUTED)
	views.name = "Views"
	words.add_child(views)
	return card
