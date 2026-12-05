extends RefCounted
## The tent's left panel, under the stage, in five tabs: the Transcript (what's said, with its
## toolbar: ui/transcript_view.gd, shown while its tab is; the panel opens on it); Here now
## (who's here: the owner, the cat, the counter, as the tent's scene writes it); The show (where it goes out and who films it, how it's doing and
## what moves it on: the tent's scene writes it too); Diary (a button: it pops the owner's diary
## up full size over the screen); ▶ Moments (tonight's replays and the kept clips, to share:
## ui/moments_view.gd, shown in the text's place while its tab is, its count tonight's not yet
## shared); and Stats (tonight's debug stats, every section, chosen from a
## row of buttons under the tabs, shown on the Stats tab: Highlights first, All at the end; the highlights' times dimmed, so the moments stand
## out). The tab and the section are kept from night to night. The tent's scene builds the
## panel, places it, writes who's here and the show, and says when to refresh. (The PD's desk
## has the right half: the transcript and the side panel were merged on 28 Nov, so it could grow.)
## (Part 11 of splitting visit.gd: see DEVLOG.md, 16 November 2026; its tabs 20 November.)

const NightStats = preload("res://scripts/bar/night_stats.gd")

const TRANSCRIPT := "TRANSCRIPT"  # the tabs
const HERE := "HERE NOW"
const SHOW := "THE SHOW"
const STATS := "STATS"
const MOMENTS := "MOMENTS"
const MOMENTS_TAB := "▶ Moments"
const TABS := [[TRANSCRIPT, "💬 Transcript"], [HERE, "Here now"], [SHOW, "📺 The show"], ["DIARY", "📖 Diary"], [MOMENTS, MOMENTS_TAB], [STATS, "Stats"]]

var text: RichTextLabel  # the tab showing (any but the transcript)
var transcript: Control  # the transcript, with its toolbar (shown in place of text while its tab is)
var moments: Control  # the Moments tab's list (shown in place of text while its tab is)
var on_moments: Callable  # the Moments tab opened: its list brought up to date (the tent's scene)
var tabs: HFlowContainer  # the four tabs, and the stats' dropdown
var section_row: HFlowContainer  # on the Stats tab: a button for each section, and All (under the tabs)
const FLASHES := 2  # a tab opened from elsewhere flashes this many times...
const FLASH_SECONDS := 0.18  # ...each way...
const FLASH_COLOUR := Color(1.8, 1.6, 1.1)  # ...this bright
var tab := TRANSCRIPT  # the tab showing (TRANSCRIPT, HERE, SHOW or STATS)
var section := "HIGHLIGHTS"  # the stats section showing (a section's title, or "ALL")
var accent: Color
var muted: Color
var on_diary: Callable  # the Diary tab: pops the book up (the tent's scene)
var _last: Array = []  # what it was last shown with (a tab or section chosen shows the same, there)
var _times := RegEx.create_from_string("(?m)^(\\d{1,2}:\\d\\dam|\\d{1,2}:\\d\\dpm)  ")


## section_buttons: where the sections' buttons go (the tent puts it under the tabs); one of
## its own if not given.
func _init(text_label: RichTextLabel, tab_row: HFlowContainer, accent_colour: Color, muted_colour: Color, section_buttons: HFlowContainer = null) -> void:
	text = text_label
	tabs = tab_row
	accent = accent_colour
	muted = muted_colour
	for each in TABS:
		var button := Button.new()
		button.name = "PanelTab_" + str(each[0]).replace(" ", "_")
		button.text = str(each[1])
		button.toggle_mode = str(each[0]) != "DIARY"
		button.button_pressed = each[0] == tab
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 34)
		button.add_theme_font_size_override("font_size", 16)
		button.set_meta("tab", str(each[0]))
		button.pressed.connect(_on_tab.bind(str(each[0])))
		tabs.add_child(button)
	section_row = section_buttons if section_buttons != null else HFlowContainer.new()
	section_row.name = "StatsSections"
	section_row.add_theme_constant_override("h_separation", 6)
	section_row.add_theme_constant_override("v_separation", 6)
	section_row.visible = false


## A tab chosen (as clicking it does): the Transcript, Here now, The show, Stats, or the Diary (popped up).
func show_tab(chosen: String) -> void:
	_on_tab(chosen)


## A tab opened from somewhere else (the top bar's 시청률 opening The show): it and the panel
## flash, so it's plain where the click went (29 Nov: it wasn't). Returns the tab's button.
func flash_tab(chosen: String) -> Button:
	for button in tabs.get_children():
		if button is Button and str(button.get_meta("tab", "")) == chosen:
			for flashed in [button, text]:
				var tween := (flashed as CanvasItem).create_tween()
				for _k in FLASHES:
					tween.tween_property(flashed, "modulate", FLASH_COLOUR, FLASH_SECONDS)
					tween.tween_property(flashed, "modulate", Color.WHITE, FLASH_SECONDS)
			return button
	return null


## A stats section chosen (as picking it from the dropdown does): its title, or "ALL".
func show_section(title: String) -> void:
	section = title
	tab = STATS
	_redo()


func _on_tab(chosen: String) -> void:
	if chosen == "DIARY":
		if on_diary.is_valid():
			on_diary.call()
	else:
		tab = chosen
		if chosen == MOMENTS and on_moments.is_valid():
			on_moments.call()
	for button in tabs.get_children():
		if button is Button and (button as Button).toggle_mode:
			(button as Button).set_pressed_no_signal(str(button.get_meta("tab", "")) == tab)
	_show_which()
	_redo()


## The transcript, or the text, as the tab is.
func _show_which() -> void:
	text.visible = tab != TRANSCRIPT and not (tab == MOMENTS and moments != null)
	if transcript != null:
		transcript.visible = tab == TRANSCRIPT
	if moments != null:
		moments.visible = tab == MOMENTS
	section_row.visible = tab == STATS


func _redo() -> void:
	if not _last.is_empty():
		refresh.callv(_last)


## Shows the tab chosen: who's here (here: the tent's text), the show (show: the tent's text), or
## tonight's stats (seated and cooking: how many now) in the section chosen.
func refresh(stats: NightStats, seated: int, cooking: int, night: int, here: String = "", show: String = "") -> void:
	_last = [stats, seated, cooking, night, here, show]
	for button in tabs.get_children():
		if button is Button and (button as Button).toggle_mode:
			(button as Button).set_pressed_no_signal(str(button.get_meta("tab", "")) == tab)
	_show_which()
	if tab == TRANSCRIPT or tab == MOMENTS:
		return
	if tab == HERE:
		text.text = "[color=#%s][b]HERE NOW[/b][/color]  [color=#%s]Night %d[/color]\n\n%s" % [accent.to_html(false), muted.to_html(false), night, here]
		return
	if tab == SHOW:
		text.text = "[color=#%s][b]THE SHOW[/b][/color]  [color=#%s]Night %d[/color]\n\n%s" % [accent.to_html(false), muted.to_html(false), night, show if show != "" else "(nothing yet)"]
		return
	var sections: Array = stats.sections(seated, cooking)
	_fill_sections(sections)
	if section != "ALL" and not sections.any(func(s): return s["title"] == section):
		section = "ALL" if sections.is_empty() else str(sections[0]["title"])
	var body := ""
	if section == "ALL":
		body = stats.panel_text(seated, cooking)
	else:
		for each in sections:
			if each["title"] == section:
				body = "[b]%s[/b]\n%s" % [each["title"], each["text"] if str(each["text"]) != "" else "(nothing yet)"]
	if section == "HIGHLIGHTS":  # (the times dimmed, so the moments stand out)
		body = _times.sub(body, "[color=#%s]$1[/color]  " % muted.to_html(false), true)
	text.text = "[color=#%s][b]STATS (debug)[/b][/color]  [color=#%s]Night %d[/color]\n\n%s" % [
		accent.to_html(false), muted.to_html(false), night, body]


## The sections' buttons (each with its tab's short name, then All), one each, in order: made
## when a section first has something, their words kept up to date (a count can change), the one
## showing pressed.
func _fill_sections(sections: Array) -> void:
	var all: Array = sections.map(func(s): return [str(s["title"]), str(s["tab"])])
	all.append(["ALL", "All"])
	var wanted := {}
	for k in all.size():
		var title := str(all[k][0])
		wanted[title] = true
		var button := section_row.get_node_or_null("Section_" + title.replace(" ", "_")) as Button
		if button == null:
			button = Button.new()
			button.name = "Section_" + title.replace(" ", "_")
			button.toggle_mode = true
			button.focus_mode = Control.FOCUS_NONE
			button.custom_minimum_size = Vector2(0, 28)
			button.add_theme_font_size_override("font_size", 14)
			button.set_meta("section", title)
			button.pressed.connect(func():
				section = title
				_redo())
			section_row.add_child(button)
		button.text = str(all[k][1])
		section_row.move_child(button, k)
	for button in section_row.get_children():
		if not wanted.has(str(button.get_meta("section", ""))):
			section_row.remove_child(button)
			button.queue_free()
	_select(section)


## The section showing, pressed (the rest not).
func _select(title: String) -> void:
	for button in section_row.get_children():
		(button as Button).set_pressed_no_signal(str(button.get_meta("section", "")) == title)


## The Moments tab's count: tonight's not yet shared ("▶ Moments · 3"), none shown at 0.
func moments_count(unshared: int) -> void:
	for button in tabs.get_children():
		if button is Button and str(button.get_meta("tab", "")) == MOMENTS:
			(button as Button).text = MOMENTS_TAB + (" · %d" % unshared if unshared > 0 else "")
