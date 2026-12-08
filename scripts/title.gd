extends Control
## The title screen: start a new bar, or open one you've played before. The loading screen's
## backdrop behind it all, its captions popping (8 Dec, the user: the old big card hid them, and
## "there's no actual overview of the game": docs/mockups/title-screen.html): top left the
## logo; in the lower left, the pitch panel (the itch page's pitch, three lines on how it plays, the
## version); in the lower right, mirroring it, New bar over Your bars: the RECENT played last, a name and owner each, the
## rest on its hover card, and All bars ▸ opening every one (ui/all_bars.gd: the details, the
## diaries, deleting). The menu (Esc, or its button top right) is the game's own
## (ui/game_menu.gd), cut down to what applies before a bar's open: Resume, Quit game, the Options.

const Text = preload("res://scripts/rules/text.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const Menu = preload("res://scripts/rules/menu.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const DiaryBook = preload("res://scripts/ui/diary_book.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const GameMenu = preload("res://scripts/ui/game_menu.gd")
const VersionTag = preload("res://scripts/ui/version_tag.gd")
const AllBars = preload("res://scripts/ui/all_bars.gd")
const HoverCard = preload("res://scripts/ui/hover_card.gd")

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const ACCENT := Ktv.ORANGE
const MUTED := Ktv.MUTED
const PANEL := Ktv.PANEL

const RECENT := 5  # bars on the title screen itself (the rest: All bars)
const LEFT := 100.0  # the logo's edge
const CORNER := 60  # the corner panels' margin from the screen's edges (the pitch panel, lower left; Your bars, lower right)
const PITCH := "A [b]pojangmacha[/b], a Korean tent bar, on a Seoul side street, 6pm to 3am, as a reality show. The owner and every customer are made up as you play."
const HOW_IT_PLAYS := ["🎥 [b]Point the camera[/b] at whoever's worth watching", "🃏 [b]Play plant cards[/b]: a phone rings, the rain comes, a round on them", "✂ [b]Cut the episode[/b] at 3am, and see how the ratings land"]

const SMALL := Vector2(470, 0)  # Your bars, the five latest
const BIG := Vector2(1080, 790)  # ...grown for All bars (up and left from its corner, clear of the left column)
const GROW_SECONDS := 0.25

var _about: PanelContainer  # the pitch panel, in the lower left
var _right: VBoxContainer  # New bar and Your bars, in the lower right corner
var _bars_panel: PanelContainer  # Your bars, in the lower right (grows for All bars)
var _bars_heading: Label  # "Your bars", or "All bars"
var _recent: VBoxContainer  # Your bars: the latest few
var _all_button: Button  # All bars (N) ▸, or ◂ Back (Esc)
var _all: AllBars  # All bars, while the panel's grown
var _grow: Tween
var _menu: GameMenu


func _ready() -> void:
	Game.start_music()
	Game.warm_up_ai()  # (so the bar's first reply doesn't wait for Ollama to load the model)
	_build_ui()
	_fill_list()
	_to_corner()
	var saved := SaveStore.list_bars().size()
	DebugLog.say("Title", "the title screen: %d %s saved" % [saved, "bar" if saved == 1 else "bars"])
	if Game.autoplay != null and not Game.autoplay.begun:  # (a batch of nights: straight in, once the screen's up)
		Game.autoplay.begun = true
		_start_autoplay.call_deferred()


## Autoplay: its bar (or a new one of its own, if it named none or that one won't load).
func _start_autoplay() -> void:
	if Game.autoplay.bar_id == "" or not Game.open_bar(Game.autoplay.bar_id):
		Game.new_bar()  # (named by the crew: the running file has it after the first night)
	elif Game.autoplay.from_command_line:
		Game.autoplay.write_running(str(Game.bar.get("name", "")))  # (a bar carried on: the phone helper names it from the first night)


func _on_new_bar_pressed() -> void:
	Game.new_bar()


func _on_bar_pressed(id: String) -> void:
	if not Game.open_bar(id):
		_fill_list()  # It's gone or broken since the list was made; refresh it.
		if _all != null and is_instance_valid(_all):
			_all.fill()


func _on_diary_pressed(bar: Dictionary) -> void:
	DebugLog.say("Title", "the diary of %s opened" % str(bar.get("id", "")))
	var book := DiaryBook.new()
	add_child(book)  # (over All bars if it's open: its Esc first)
	book.open(bar.get("diary", []), "%s's diary" % bar.get("owner", {}).get("name", ""), -1, str(bar.get("id", "")), bar.get("show", {}).get("seasons", []), str(bar.get("name", "")))


## All bars: Your bars grown big (up and left from its corner), every bar in it with its details
## (ui/all_bars.gd); ◂ Back or Esc shrinks it back to the five latest.
func open_all() -> void:
	if _all != null and is_instance_valid(_all):
		return
	DebugLog.say("Title", "All bars opened: %d" % SaveStore.list_bars().size())
	_all = AllBars.new()
	_all.open_bar.connect(_on_bar_pressed)
	_all.read_diary.connect(_on_diary_pressed)
	_all.closed.connect(close_all)
	_recent.visible = false
	_recent.get_parent().add_child(_all)
	_recent.get_parent().move_child(_all, _recent.get_index() + 1)
	_bars_heading.text = "All bars"
	_captions(false)  # (the grown panel's where they'd pop)
	_all_button.text = "◂ Back (Esc)"
	_all_button.tooltip_text = Text.tip("Back to your five latest bars.")
	_resize(BIG)


## Back to the five latest (a bar deleted in All bars gone from them too).
func close_all() -> void:
	if _all == null or not is_instance_valid(_all):
		return
	DebugLog.say("Title", "All bars closed")
	_all.get_parent().remove_child(_all)
	_all.queue_free()
	_all = null
	_recent.visible = true
	_bars_heading.text = "Your bars"
	_fill_list()
	_resize(SMALL)
	_captions(true)


## The backdrop's TV captions popping (LoadingScreen's reel, in the gap above the tent), or not.
func _captions(on: bool) -> void:
	var reel := find_child("CaptionReel", true, false) as Control
	if reel != null:
		reel.visible = on
		reel.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _toggle_all() -> void:
	if _all != null and is_instance_valid(_all):
		close_all()
	else:
		open_all()


## Your bars growing to (or shrinking from) All bars' size, quickly.
func _resize(to: Vector2) -> void:
	if _grow != null and _grow.is_valid():
		_grow.kill()
	_grow = create_tween()
	_grow.tween_property(_bars_panel, "custom_minimum_size", to, GROW_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if to == SMALL:
		_grow.tween_callback(_to_corner)  # (back to the five's own size: a control never shrinks by itself)


## The corner panels' look (the pitch panel and Your bars, alike).
static func _corner_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.075, 0.165, 0.86)
	style.border_color = Color("3a3760")
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(16)
	return style


## The right column in its corner, its own size (grown up and left from there).
func _to_corner() -> void:
	_right.reset_size()
	_right.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, CORNER)
	_about.reset_size()
	_about.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, CORNER)


## Your bars: the RECENT played last (SaveStore lists them newest first), each its name and owner and
## the day, its hover the rest; with none yet, saying so.
func _fill_list() -> void:
	for child in _recent.get_children():
		_recent.remove_child(child)
		child.queue_free()
	var bars := SaveStore.list_bars()
	_all_button.text = "All bars (%d) ▸" % bars.size()
	_all_button.tooltip_text = Text.tip("Every bar you've played, with all its details: open one, read its diary, or delete an old one.")
	_all_button.visible = not bars.is_empty()
	if bars.is_empty():
		var none := Label.new()
		none.name = "NoBars"
		none.text = "No bars yet. Start a new one, and its owner and name will be invented for you."
		none.add_theme_color_override("font_color", MUTED)
		none.add_theme_font_size_override("font_size", 17)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.custom_minimum_size = Vector2(SMALL.x - 32, 0)  # (its width from the start: a wrapping line measured narrow stands tall, and the corner's column never shrinks back)
		_recent.add_child(none)
		return
	for i in mini(RECENT, bars.size()):
		_recent.add_child(_recent_button(bars[i], i))


func _recent_button(bar: Dictionary, index: int) -> Button:
	var button := Button.new()
	button.name = "Recent%d" % index
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	button.custom_minimum_size = Vector2(0, 58)
	button.add_theme_font_size_override("font_size", 17)
	button.text = AllBars.short(bar)
	HoverCard.attach(button, AllBars.card(bar))
	button.pressed.connect(_on_bar_pressed.bind(str(bar["id"])))
	var when := Ktv.label(AllBars.day(int(bar.get("last_played", 0))) + (" · " + AllBars.CREWS if bool(bar.get("autoplay", false)) else ""), 13, MUTED)
	when.name = "RecentDay"
	when.mouse_filter = Control.MOUSE_FILTER_IGNORE
	when.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	when.position = Vector2(-150, 6)
	when.size = Vector2(140, 20)
	button.add_child(when)
	return button


func _build_ui() -> void:
	# The loading screen's night, tent, rays and ribbons behind it all, with Korean TV captions
	# popping up either side: nothing big over them now.
	var backdrop := LoadingScreen.new()
	backdrop.name = "Backdrop"
	backdrop.backdrop = true
	add_child(backdrop)

	var left := VBoxContainer.new()  # the logo, top left
	left.name = "TitleLeft"
	left.position = Vector2(LEFT, 170)
	left.add_theme_constant_override("separation", 18)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)

	var title := Label.new()
	title.text = "KTBT"
	title.add_theme_font_size_override("font_size", 120)
	title.add_theme_color_override("font_color", Ktv.CREAM)
	title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	Ktv.title_card(title, 24, Ktv.PINK.darkened(0.15), Vector2(6, 8))
	left.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Korean Tent Bar Tropes"
	subtitle.add_theme_font_size_override("font_size", 32)
	subtitle.add_theme_color_override("font_color", Ktv.YELLOW)
	subtitle.add_theme_constant_override("outline_size", 8)
	subtitle.add_theme_color_override("font_outline_color", Ktv.INK)
	left.add_child(subtitle)

	# What the game is, for a first-timer, in the lower left: Your bars' shape, mirrored (8 Dec, the
	# user: in the middle it went over the tent's roof), the version at its foot.
	var about := PanelContainer.new()
	about.name = "TitleOverview"
	about.add_theme_stylebox_override("panel", _corner_style())
	about.custom_minimum_size = SMALL
	about.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(about)
	about.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, CORNER)
	_about = about
	var about_col := VBoxContainer.new()
	about_col.add_theme_constant_override("separation", 10)
	about.add_child(about_col)
	var about_heading := Label.new()
	about_heading.text = "Be the PD of your own tent bar show"
	about_heading.add_theme_font_size_override("font_size", 22)
	about_heading.add_theme_color_override("font_color", ACCENT)
	about_col.add_child(about_heading)
	var words := RichTextLabel.new()
	words.name = "TitleOverviewText"
	words.bbcode_enabled = true
	words.fit_content = true
	words.scroll_active = false
	words.custom_minimum_size = Vector2(SMALL.x - 32, 0)  # (its width from the start: see NoBars)
	words.add_theme_font_size_override("normal_font_size", 18)
	words.add_theme_font_size_override("bold_font_size", 18)
	words.add_theme_color_override("default_color", Ktv.LIGHT)
	words.text = Glossary.explain_hangul(PITCH.replace("[b]pojangmacha[/b]", Text.hint("포장마차 (pojangmacha): a tent bar on the street, open all night: plastic stools, soju and something on the stove.", "pojangmacha"))) + "

" + "
".join(PackedStringArray(HOW_IT_PLAYS))
	about_col.add_child(words)
	var version := VersionTag.make()  # (hover: when; click: the notes)
	version.size_flags_horizontal = Control.SIZE_SHRINK_END
	about_col.add_child(version)

	_right = VBoxContainer.new()  # New bar, then Your bars under it, in the lower right
	var right := _right
	right.name = "TitleRight"
	right.add_theme_constant_override("separation", 16)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(right)
	right.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, CORNER)
	var new_button := Button.new()
	new_button.name = "NewBarButton"
	new_button.text = "New bar"
	new_button.custom_minimum_size = Vector2(SMALL.x, 72)
	new_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	new_button.add_theme_font_size_override("font_size", 28)
	new_button.tooltip_text = Text.tip("Start a new bar: its owner, its name and its tent are invented for you, then its first night opens.")
	new_button.pressed.connect(_on_new_bar_pressed)
	right.add_child(new_button)

	_bars_panel = PanelContainer.new()  # Your bars (grows for All bars)
	_bars_panel.name = "YourBars"
	_bars_panel.add_theme_stylebox_override("panel", _corner_style())
	_bars_panel.custom_minimum_size = SMALL
	_bars_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	right.add_child(_bars_panel)
	var bars_col := VBoxContainer.new()
	bars_col.add_theme_constant_override("separation", 6)
	_bars_panel.add_child(bars_col)
	_bars_heading = Label.new()
	_bars_heading.name = "YourBarsHeading"
	_bars_heading.text = "Your bars"
	_bars_heading.add_theme_font_size_override("font_size", 22)
	_bars_heading.add_theme_color_override("font_color", ACCENT)
	bars_col.add_child(_bars_heading)
	_recent = VBoxContainer.new()
	_recent.name = "RecentBars"
	_recent.add_theme_constant_override("separation", 6)
	bars_col.add_child(_recent)
	_all_button = Button.new()
	_all_button.name = "AllBarsButton"
	_all_button.flat = true
	_all_button.focus_mode = Control.FOCUS_NONE
	_all_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_all_button.add_theme_font_size_override("font_size", 18)
	_all_button.add_theme_color_override("font_color", Ktv.YELLOW)
	_all_button.pressed.connect(_toggle_all)
	bars_col.add_child(_all_button)

	# The menu (Esc, or its button top right), over it all, keeping itself last for the clicks.
	_menu = GameMenu.new()
	_menu.build(LoadingScreen.SIZE, "on the title screen")
	_menu.quit_pressed.connect(func():
		DebugLog.say("Menu", "Quit game, from the title screen")
		Game.quit())
	add_child(_menu)
