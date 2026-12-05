extends HBoxContainer
## The top bar, across the window above the tent: the bar's name, an OFFLINE badge (only offline,
## so canned characters are never mistaken for the AI), the moment line (its hover a card of the
## night's facts), tonight's 시청률 (its hover, and a click: the side panel's The show), the
## minute-by-minute line beside it, Try again (only if the owner couldn't be invented), and room for
## the menu's own button. The camera's slot after the name: ● REC and ▶ 리플레이 (bar/pd_desk.gd's
## build_rec; the user, 5 Dec: "in the top bar between the pocha name and the live details"). It builds itself; the tent's scene fills it in and answers it; the crew's
## badge goes on the end (ui/crew_controls.gd). (Built out of visit.gd's _build_ui: see DEVLOG.md,
## 5 December 2026.)

const HoverCard = preload("res://scripts/ui/hover_card.gd")
const MinuteGraph = preload("res://scripts/ui/minute_graph.gd")
const GameMenu = preload("res://scripts/ui/game_menu.gd")
const PixelFrame = preload("res://scripts/ui/pixel_frame.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const GRAPH_SIZE := Vector2(170, 30)  # the minute line, beside the 시청률 (a glance: its hover has the figures)

signal hovered(what: String)  # "moment", "ratings" or "graph": its hover opened (for the stats)
signal ratings_clicked
signal try_again_pressed

var title_label: Label
var mode_label: Label
var camera_slot: HBoxContainer  # ● REC and ▶ 리플레이, after the name (the moment line moves right to make room)
var moment_label: HoverCard  # "S2 · EP 4/10 · Thu 14 Nov · 11:42pm · ☂ · ▶ 1×" (NightRules.moment_line)
var ratings_label: HoverCard  # 시청률: tonight's so far, the final at 3am, or last time's
var minutes_graph: MinuteGraph
var try_again: Button


## Lays the bar out, across the top of the window (screen: its size).
func build(screen: Vector2) -> void:
	position = Vector2(24, 10)
	size = Vector2(screen.x - 48, 44)
	add_theme_constant_override("separation", 18)
	title_label = Label.new()
	title_label.name = "BarName"
	title_label.text = "KTBT  ·  A new bar"
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", Ktv.ORANGE)
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_label.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(title_label)
	mode_label = Label.new()
	mode_label.name = "ModeLabel"
	mode_label.add_theme_color_override("font_color", Color.BLACK)
	mode_label.add_theme_stylebox_override("normal", badge(Ktv.YELLOW))
	mode_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mode_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mode_label.mouse_filter = Control.MOUSE_FILTER_PASS
	mode_label.visible = false
	add_child(mode_label)
	camera_slot = HBoxContainer.new()
	camera_slot.name = "CameraSlot"
	camera_slot.add_theme_constant_override("separation", 12)
	camera_slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	camera_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(camera_slot)
	moment_label = HoverCard.new()
	moment_label.name = "MomentLabel"
	moment_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	moment_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	moment_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	moment_label.clip_text = true
	moment_label.mouse_filter = Control.MOUSE_FILTER_STOP  # (for its hover: the rest of the night's facts)
	moment_label.shown.connect(func(): hovered.emit("moment"))
	add_child(moment_label)
	ratings_label = HoverCard.new()
	ratings_label.shown.connect(func(): hovered.emit("ratings"))
	ratings_label.name = "RatingsLabel"
	ratings_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ratings_label.mouse_filter = Control.MOUSE_FILTER_STOP  # (for its hover, and a click: the side panel's The show)
	ratings_label.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ratings_label.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			ratings_clicked.emit())
	ratings_label.visible = false
	add_child(ratings_label)
	# The minute-by-minute line beside it (29 Nov: it was on the desk too, as a second number in
	# the same units): the night so far at a glance, its last point now and its red dot the peak;
	# the hover has the figures (a card: MinuteRatings.card).
	minutes_graph = MinuteGraph.new()
	minutes_graph.name = "TopMinutesGraph"
	minutes_graph.custom_minimum_size = GRAPH_SIZE
	minutes_graph.size_flags_horizontal = Control.SIZE_SHRINK_END
	minutes_graph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	minutes_graph.visible = false  # (till a night's open)
	minutes_graph.shown.connect(func(): hovered.emit("graph"))
	add_child(minutes_graph)
	try_again = Button.new()
	try_again.name = "TryAgainButton"
	try_again.text = "Try again"
	try_again.tooltip_text = Text.tip("Ask the AI for the owner again.")
	try_again.custom_minimum_size = Vector2(150, 40)
	try_again.visible = false
	try_again.pressed.connect(func(): try_again_pressed.emit())
	add_child(try_again)
	var menu_room := Control.new()  # (where the menu's own button sits, over the top bar: ui/game_menu.gd)
	menu_room.name = "MenuButtonRoom"
	menu_room.custom_minimum_size = Vector2(GameMenu.BUTTON_SIZE.x, 40)
	menu_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(menu_room)


## A badge's ground in pixels (pixel_frame.gd): the OFFLINE badge's, the crew's.
static func badge(colour: Color) -> StyleBoxTexture:
	return PixelFrame.style([colour, colour.darkened(0.35), colour.lightened(0.15), colour.darkened(0.12)], Vector2(9, 6))
