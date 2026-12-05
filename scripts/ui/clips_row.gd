extends VBoxContainer
## Tonight's clips (클립) under the 3am diary page (rules/pin_cut.gd; the mockup's
## docs/mockups/3am-clips.html): one a pin kept, the short cuts the channel puts out online,
## each a card with its speaker's face, its length, the line and its views; the most watched
## lit. Each card's hover says what it was and why it did as well as it did. None: hidden. A
## clip with its film kept (Stage 4's videos: docs/mockups/videos.html, 1) shows it on top instead
## of the face: the most watched on a loop, the others while hovered (ui/film_view.gd).

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const PinCut = preload("res://scripts/rules/pin_cut.gd")
const Names = preload("res://scripts/rules/names.gd")
const RED := Color("e0413a")

const CARD := Vector2(250, 104)
const FACE := Vector2(48, 60)
const FILM := Vector2(112, 63)  # a clip's film, in the face's place beside the words (16:9: the page must fit the window)
const CARD_FILM := Vector2(280, 104)  # a card with a film: a little wider, no taller

var share := Callable()  # (clip): Share ▸ on a card with its film (bar/share.gd), if wired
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
## bar_id: whose films (a clip's "film", kept beside the bar's save).
func show_clips(clips: Array, picture: Callable, bar_id: String = "") -> void:
	for card in _cards.get_children():
		_cards.remove_child(card)
		card.queue_free()
	_shown = clips.duplicate(true)
	for clip in clips:
		var film := FilmView.from_kept(bar_id, clip.get("film", {}))
		_cards.add_child(_card(clip, picture.call(str(clip.get("speaker", ""))), film))


## Whether there are clips to show.
func has_clips() -> bool:
	return not _shown.is_empty()


## The clips shown, for the tests.
func shown() -> Array:
	return _shown


func _card(clip: Dictionary, face: Variant, film: FilmView = null) -> PanelContainer:
	var best := bool(clip.get("best", false))
	var card := PanelContainer.new()
	card.name = "Clip"
	card.custom_minimum_size = CARD if film == null else CARD_FILM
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
	if film != null:
		row.add_child(_film_thumb(clip, film, best))
	var thumb := Control.new()  # (the face, with ▶ and the clip's length over it)
	thumb.visible = film == null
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
	var said := Ktv.label("%s: «%s»" % [Names.given_name(str(clip.get("speaker", ""))), Text.shorten(str(clip.get("text", "")), 54 if film == null else 40)], 14, Ktv.LIGHT)  # (beside a film: shorter, the card no taller)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.custom_minimum_size = Vector2(CARD.x - FACE.x - 36 if film == null else CARD_FILM.x - FILM.x - 36, 0)
	said.size_flags_vertical = Control.SIZE_EXPAND_FILL
	words.add_child(said)
	var views := Ktv.label(((("★ %s · MOST WATCHED" if film == null else "★ %s") % PinCut.views_text(clip).to_upper()) if best else PinCut.views_text(clip).to_upper()), 12, Ktv.PINK if best else Ktv.MUTED)  # (beside a film: the border and the loop say it's the most watched)
	views.name = "Views"
	views.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	views.custom_minimum_size = Vector2(said.custom_minimum_size.x, 0)  # (a width, or it wraps at every word)
	words.add_child(views)
	return card


## A clip's film on its card: playing on a loop if it's the most watched, else while hovered
## (its first frame till then), with ▶ and its length over it.
func _film_thumb(clip: Dictionary, film: FilmView, best: bool) -> Control:
	var thumb := Control.new()
	thumb.name = "ClipFilm"
	thumb.custom_minimum_size = FILM
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.name = "Film"
	film.size = FILM
	film.mouse_filter = Control.MOUSE_FILTER_PASS  # (its hover plays it; the card's hover says what it was)
	film.hover_plays = not best
	film.tooltip_text = Text.tip(PinCut.clip_tip(clip))
	if best:
		film.play()
	thumb.add_child(film)
	var play := Ktv.label("▶ " + PinCut.length_text(clip) + (" ⟲" if best else ""), 11, Ktv.CREAM)
	play.add_theme_stylebox_override("normal", Ktv.pill(RED, 3, 0, 4, false))
	play.position = Vector2(4, 4)
	thumb.add_child(play)
	if share.is_valid():  # (its film's moment, branded, to post: docs/mockups/share.html, 4)
		var button := Button.new()
		button.name = "ClipShare"
		button.text = "Share ▸"
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 11)
		button.tooltip_text = Text.tip("Saves this clip, with the game's mark on it, wide and vertical, to post: into your Downloads folder (KTBT).")
		button.pressed.connect(func():
			button.disabled = true
			button.text = "Saved ✓"
			share.call(clip))
		thumb.add_child(button)
		button.reset_size()
		button.position = FILM - button.get_combined_minimum_size() - Vector2(3, 3)
	return thumb
