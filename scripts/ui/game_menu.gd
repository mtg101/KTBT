extends Control
## The game's menu, the same on every screen: its own "☰ Menu (Esc)" button in the top right (where
## the bar's top bar has it), over everything, and Esc, both opening and closing it on the title
## screen, while a bar opens (the loading screen, setting up a new show, "Previously on…", stepping
## in) and in the bar. As most games' Esc menus: the screen dims, and
## a window in the middle has the Commands (Resume, then Quit game) as a stack of wide buttons, the
## ⚙ Options (ui/options_menu.gd: Screen and Sound) and 🧪 Testing (the Sound test…). That's all
## there is on the title screen and while a bar opens; once a bar's open, the bar adds its own
## Commands (closing the bar, the crew's row: visit.gd) between Resume and Quit game. A click
## outside it closes it, as does Esc again or Resume; closing it closes the Sound test too.
## Opening it is noted ("Menu: the Esc menu opened on the title screen"), and so is each sound
## played from the Sound test; the bar counts both in tonight's stats (open_changed, sound_played).

const DebugLog = preload("res://scripts/debug_log.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const PixelFrame = preload("res://scripts/ui/pixel_frame.gd")
const Text = preload("res://scripts/rules/text.gd")
const OptionsMenu = preload("res://scripts/ui/options_menu.gd")
const SoundTest = preload("res://scripts/ui/sound_test.gd")

## Opened or closed (Esc, Resume, a click outside, the screen's own button): before it's sized, so a
## screen can show or hide its own Commands first.
signal open_changed(on: bool)
## Quit game pressed (the menu's closed first): the screen decides (the bar asks first if tonight's open).
signal quit_pressed
## The Sound test opened (sound "") or a sound played from it.
signal sound_test_used(sound: String)

const WIDTH := 600.0  # (the window's width, whatever's in it: a long line wraps)
const BUTTON_SIZE := Vector2(140, 44)  # the menu's own button, top right (as the bar's top bar: 24 in, 10 down, 44 high)
const BUTTON_AT := Vector2(1920 - 24 - 140, 10)
## Over everything, the screens before the night too (the setup, the edit suite and "Previously on…"
## are at 40): the dim, the window, the Sound test, the button.
const Z_DIM := 50
const BUTTON_HEIGHT := 44.0  # the Commands, a stack of wide buttons as in most games' Esc menus
const LABEL_WIDTH := 170.0  # an option's name, so their sliders line up
const ACCENT := Ktv.ORANGE

## Where it is, for the notes ("on the title screen", "while the bar opens", "in the bar").
var where := ""
var button: Button  # "☰ Menu (Esc)", top right
var dim: ColorRect
var panel: PanelContainer
var buttons: VBoxContainer  # the Commands: Resume, then a screen's own (the bar's), with Quit game after
var quit_button: Button
var options: OptionsMenu
var testing: VBoxContainer  # the Testing section, its tools in "TestTools"
var sound_test: SoundTest  # (made the first time it's opened)
var _screen := Vector2(1920, 1080)


## Built for a screen of this size, closed.
func build(screen_size: Vector2, place: String) -> void:
	name = "GameMenu"
	where = place
	_screen = screen_size
	size = screen_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # (only its dim and window take clicks, and only while it's open)
	dim = ColorRect.new()
	dim.name = "MenuDim"
	dim.color = Color(0, 0, 0, 0.55)
	dim.size = screen_size
	dim.z_index = Z_DIM  # (under the menu, over everything else)
	dim.visible = false
	dim.mouse_filter = Control.MOUSE_FILTER_STOP  # (a click outside the menu closes it, and doesn't reach what's behind)
	dim.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			set_open(false))
	add_child(dim)
	panel = PanelContainer.new()
	panel.name = "OptionsPanel"
	panel.position = Vector2((screen_size.x - WIDTH) / 2, 60)
	panel.custom_minimum_size = Vector2(WIDTH, 0)
	panel.size = Vector2(WIDTH, 0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.z_index = Z_DIM + 1  # over the tent, the bubbles, the captions and the screens before the night
	panel.visible = false
	panel.add_theme_stylebox_override("panel", PixelFrame.style([Ktv.PANEL, ACCENT, PixelFrame.PANEL[2], PixelFrame.PANEL[3]]))  # (its edge in the accent: it's over the screen)
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "Menu"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 26)
	heading.add_theme_color_override("font_color", ACCENT)
	column.add_child(heading)
	var commands := _section(column, "Commands")
	commands.name = "Commands"
	buttons = VBoxContainer.new()
	buttons.name = "MenuButtons"
	buttons.add_theme_constant_override("separation", 8)
	commands.add_child(buttons)
	var resume := Button.new()
	resume.name = "MenuClose"
	resume.text = "Resume (Esc)"
	resume.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	resume.tooltip_text = Text.tip("Back to the game. (In a bar, the night carries on while the menu's up.)")
	resume.pressed.connect(set_open.bind(false))
	buttons.add_child(resume)
	quit_button = Button.new()  # (after the bar's own Commands: the crew's row goes second)
	quit_button.name = "QuitButton"
	quit_button.text = "Quit game"
	quit_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	quit_button.tooltip_text = Text.tip("Saves and quits. If a bar's open, it asks first: close up and write up tonight, then quit, or quit now (tonight won't count).")
	quit_button.pressed.connect(func():
		set_open(false)
		quit_pressed.emit())
	commands.add_child(quit_button)
	var options_section := _section(column, "⚙ Options")
	options_section.name = "Options"
	options = OptionsMenu.new()
	options.build(options_section, LABEL_WIDTH)
	# Testing: tools for trying one part of the game on its own (the Sound test first; more as
	# they're needed), a section of their own rather than a button in Sound's corner (29 Nov).
	testing = _section(column, "🧪 Testing")
	testing.name = "Testing"
	var about_testing := Label.new()
	about_testing.text = "Try one part of the game on its own."
	about_testing.add_theme_font_size_override("font_size", 15)
	about_testing.add_theme_color_override("font_color", Ktv.MUTED)
	testing.add_child(about_testing)
	var tools := HFlowContainer.new()
	tools.name = "TestTools"
	tools.add_theme_constant_override("h_separation", 8)
	testing.add_child(tools)
	var sound_test_button := Button.new()  # every sound by group, to listen to (ui/sound_test.gd)
	sound_test_button.name = "SoundTestButton"
	sound_test_button.text = "Sound test…"
	sound_test_button.tooltip_text = Text.tip("Every sound in the game by group, each with a play button and what it's for: listen to them all in a minute.")
	sound_test_button.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	sound_test_button.pressed.connect(open_sound_test)
	tools.add_child(sound_test_button)
	button = Button.new()
	button.name = "OptionsButton"
	button.text = "☰ Menu (Esc)"
	button.tooltip_text = Text.tip("The menu: the options (speech bubbles, TV captions, reading pauses, sound, music), the sound test and quitting the game; in a bar, closing it and letting the crew run it too.")
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE  # (so Enter and Esc go to the screen and the menu, not to it)
	button.position = Vector2(screen_size.x - (1920 - BUTTON_AT.x), BUTTON_AT.y)
	button.size = BUTTON_SIZE
	button.custom_minimum_size = BUTTON_SIZE
	button.z_index = Z_DIM + 3
	button.toggled.connect(set_open)
	add_child(button)


## Kept last among the screen's own children, so it gets the clicks over whatever's opened since
## (the setup, the edit suite, "Previously on…": clicks go to what's last, whatever's drawn on top).
func _enter_tree() -> void:
	var host := get_parent()
	if host != null and not host.child_entered_tree.is_connected(_sibling_added):
		host.child_entered_tree.connect(_sibling_added)
	_stay_last.call_deferred()


func _exit_tree() -> void:
	var host := get_parent()
	if host != null and host.child_entered_tree.is_connected(_sibling_added):
		host.child_entered_tree.disconnect(_sibling_added)


func _sibling_added(node: Node) -> void:
	if node != self:
		_stay_last.call_deferred()


func _stay_last() -> void:
	var host := get_parent()
	if host != null and is_inside_tree() and get_index() != host.get_child_count() - 1:
		host.move_child(self, -1)


## Esc opens and closes it, on every screen (they leave Esc to it). A box being typed in takes its
## own Esc first (the search, the PD's writing box), and so does an open diary (group "esc_closes").
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_ESCAPE:
		return
	if not is_open():
		for other in get_tree().get_nodes_in_group("esc_closes"):
			if other is CanvasItem and (other as CanvasItem).is_visible_in_tree():
				return
	set_open(not is_open())
	get_viewport().set_input_as_handled()


func is_open() -> bool:
	return panel.visible


## Open or close it: in the middle of the screen, the screen dimmed behind it. Noted as it opens.
func set_open(on: bool) -> void:
	if on == panel.visible:
		return
	panel.visible = on
	dim.visible = on
	button.set_pressed_no_signal(on)
	if not on and sound_test != null and sound_test.visible:  # (closing the menu closes the sound test too)
		sound_test.stop_sound()
		sound_test.visible = false
	open_changed.emit(on)
	if on:
		panel.reset_size()
		var too_wide := ""
		if panel.size.x > WIDTH + 0.5:  # (something in it asked for more: named in the note, and wrapped)
			too_wide = "; %s asked for %.0f wide, wrapped" % [_widest(panel), panel.size.x]
			for label in panel.find_children("*", "Label", true, false):
				if (label as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and (label as Label).get_combined_minimum_size().x > WIDTH / 2:
					(label as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			panel.reset_size()
		panel.position = ((_screen - panel.size) / 2).round()
		DebugLog.say("Menu", "The Esc menu opened %s (%.0f x %.0f at %.0f, %.0f%s)" % [where, panel.size.x, panel.size.y, panel.position.x, panel.position.y, too_wide])


## Menu → Testing → Sound test…: every sound by group, over the menu (ui/sound_test.gd).
func open_sound_test() -> void:
	if sound_test == null:
		sound_test = SoundTest.new()
		sound_test.z_index = Z_DIM + 2  # (over the menu)
		sound_test.played.connect(func(sound: String): sound_test_used.emit(sound))
		add_child(sound_test)
	move_child(sound_test, get_child_count() - 1)  # (last, so it gets the clicks)
	sound_test.visible = true
	sound_test.reset_size()
	sound_test.position = ((_screen - sound_test.size) / 2).round()
	sound_test_used.emit("")
	DebugLog.say("Menu", "The sound test opened %s" % where)


## The deepest part of the window asking for more than its width, by its path ("Commands/CrewRow").
static func _widest(root: Control) -> String:
	var found := root
	var looking := true
	while looking:
		looking = false
		for child in found.get_children():
			if child is Control and (child as Control).visible and (child as Control).get_combined_minimum_size().x > WIDTH - 40:
				found = child
				looking = true
				break
	return str(root.get_path_to(found)) if found != root else "its frame"


## A section of the menu: its heading in the accent, a rule under it, and a column for what's in it.
static func _section(column: VBoxContainer, title: String) -> VBoxContainer:
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 20)
	heading.add_theme_color_override("font_color", ACCENT)
	column.add_child(heading)
	var rule := ColorRect.new()
	rule.color = ACCENT.darkened(0.3)
	rule.custom_minimum_size = Vector2(0, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(rule)
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 10)
	column.add_child(section)
	return section
