extends PanelContainer
## The end of the night's page, over everything at 3am: the owner's diary (or, after a finale,
## the season looked back on), tonight's clips under it, the note and pictures while the faces
## after closing are made, and its buttons (another night, the season, the next season's meeting,
## recasting a face, closing the bar). It builds itself; the tent's scene fills it in and answers
## its buttons. (Built out of visit.gd's _build_ui: see DEVLOG.md, 5 December 2026.)

const DiaryPage = preload("res://scripts/ui/diary_page.gd")
const SeasonPage = preload("res://scripts/ui/season_page.gd")
const ClipsRow = preload("res://scripts/ui/clips_row.gd")
const PixelFrame = preload("res://scripts/ui/pixel_frame.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const WIDTH := 880.0
const TOP := 110.0  # (from the window's top)
const SHOOT_BIG := Vector2(96, 120)  # the newest picture made after closing (the model's are 768 x 960)

signal next_night_pressed
signal season_toggled
signal season_setup_pressed
signal recast_pressed
signal put_off_pressed  # the faces after closing stopped after this picture
signal leave_pressed

var diary_page: DiaryPage
var clips_row: ClipsRow  # tonight's clips, under the page (rules/pin_cut.gd)
var season_page: SeasonPage  # after a finale, in the diary's place
var backstage: Label  # what's going on backstage while the faces after closing are made
var shoot: HBoxContainer  # each picture as it's made after closing
var shoot_latest: TextureRect  # ... the newest, big
var shoot_caption: Label
var shoot_strip: HBoxContainer  # ... and the ones before it, small
var put_off_button: Button
var next_night: Button
var season_button: Button
var season_setup_button: Button
var recast_button: Button
var leave_button: Button


const Z := 25  # over everything on the stage (the cat, name tags, bubbles, captions), under Options and the TV screens

## Lays the page out, its buttons hidden but another night's (screen: the window's size).
func build(screen: Vector2) -> void:
	name = "NightSummary"
	position = Vector2((screen.x - WIDTH) / 2, TOP)
	size = Vector2(WIDTH, 0)
	add_theme_stylebox_override("panel", PixelFrame.style(PixelFrame.PANEL))  # (a frame in pixels, as the stage: pixel_frame.gd)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_index = Z
	visible = false
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	add_child(column)
	# The owner's diary is the end of the night (the numbers are in the side panel's Stats tab).
	diary_page = DiaryPage.new()
	diary_page.name = "DiaryPage"
	diary_page.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(diary_page)
	clips_row = ClipsRow.new()
	column.add_child(clips_row)
	season_page = SeasonPage.new()
	season_page.name = "SeasonPage"
	season_page.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	season_page.visible = false
	column.add_child(season_page)
	_build_backstage(column)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	column.add_child(buttons)
	put_off_button = _button(buttons, "PutOffFacesButton", "Do it another time", Vector2(200, 48), put_off_pressed,
		"Stop making faces for tonight: the picture being made is finished, and every face and mood done so far is kept. Whoever's not done yet gets theirs after another night.")
	put_off_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER  # (in the buttons' row, there before the first picture's out)
	put_off_button.visible = false
	season_button = _button(buttons, "SeasonButton", "", Vector2(140, 48), season_toggled, "The season looked back on, or the diary.")
	season_button.visible = false
	season_setup_button = _button(buttons, "SeasonSetupButton", "", Vector2(220, 48), season_setup_pressed,
		"The production meeting for the next season: its length and the content setting (the rest belong to the bar).")
	season_setup_button.visible = false
	recast_button = _button(buttons, "RecastButton", "📷  Recast a face", Vector2(220, 48), recast_pressed,
		"Have new casting photos taken of a regular (about half a minute), and pick one for their face on the show. Only now, while the image model has the GPU between nights.")
	recast_button.visible = false
	next_night = _button(buttons, "NextNightButton", "Open for another night", Vector2(260, 48), next_night_pressed, "")
	leave_button = _button(buttons, "SummaryLeaveButton", "Close the bar", Vector2(200, 48), leave_pressed, "")


## The note beside the pictures while the faces after closing are made (the note beside the shoot,
## not above it: the page, the shoot and the buttons fit the window).
func _build_backstage(column: VBoxContainer) -> void:
	backstage = Label.new()
	backstage.name = "BackstageNote"
	backstage.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	backstage.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	backstage.custom_minimum_size = Vector2(440, 0)
	backstage.add_theme_font_size_override("font_size", 16)
	backstage.add_theme_color_override("font_color", Ktv.MUTED)
	backstage.visible = false
	var row := HBoxContainer.new()
	row.name = "BackstageRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(row)
	row.add_child(backstage)
	shoot = HBoxContainer.new()
	shoot.name = "BackstageShoot"
	shoot.alignment = BoxContainer.ALIGNMENT_CENTER
	shoot.add_theme_constant_override("separation", 16)
	shoot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shoot.visible = false
	row.add_child(shoot)
	shoot_latest = picture(null, SHOOT_BIG, "")
	shoot_latest.name = "ShootLatest"
	shoot.add_child(shoot_latest)
	var shoot_column := VBoxContainer.new()
	shoot_column.alignment = BoxContainer.ALIGNMENT_CENTER
	shoot_column.add_theme_constant_override("separation", 6)
	shoot_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shoot.add_child(shoot_column)
	shoot_caption = Label.new()
	shoot_caption.name = "ShootCaption"
	shoot_caption.add_theme_font_size_override("font_size", 16)
	shoot_caption.add_theme_color_override("font_color", Ktv.MUTED)
	shoot_column.add_child(shoot_caption)
	shoot_strip = HBoxContainer.new()
	shoot_strip.name = "ShootStrip"
	shoot_strip.add_theme_constant_override("separation", 6)
	shoot_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shoot_column.add_child(shoot_strip)


## A picture made after closing, at a size, with its hover.
static func picture(texture: Texture2D, at_size: Vector2, tip: String) -> TextureRect:
	var shown := TextureRect.new()
	shown.texture = texture
	shown.custom_minimum_size = at_size
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shown.tooltip_text = Text.tip(tip)
	return shown


func _button(row: HBoxContainer, button_name: String, words: String, at_size: Vector2, pressed_signal: Signal, tip: String) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = words
	button.custom_minimum_size = at_size
	if tip != "":
		button.tooltip_text = Text.tip(tip)
	button.pressed.connect(func(): pressed_signal.emit())
	row.add_child(button)
	return button
