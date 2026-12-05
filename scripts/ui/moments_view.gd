extends ScrollContainer
## The side panel's ▶ Moments tab (docs/mockups/moments.html, 2; bar/tonights_moments.gd keeps
## what's in it): TONIGHT · 다시 보기, tonight's replays and tropes, newest first; then 클립 · CLIPS,
## the clips the show kept. Each a row: its moment (playing while hovered, ▶ and its length over
## it, Share ▸ on its corner as on 3am's clip cards, Saved ✓ once it has been; a click on it plays
## it again on the replay screen), what it was and when, and the line. Shown in the transcript's place while its tab is.

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const PinCut = preload("res://scripts/rules/pin_cut.gd")
const Names = preload("res://scripts/rules/names.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")

const RED := Color("e0413a")  # (the clip cards' ▶ pill)
const GOOD := Color("6fe3b5")
const THUMB := Vector2(128, 72)
const THUMB_FRAMES := 48  # a replay's thumbnail plays at most this many of its frames

signal share_replay(id: int)
signal share_clip(clip: Dictionary)
signal watch_replay(id: int)  # (a click on its picture: played again on the replay screen)
signal watch_clip(clip: Dictionary)

var rows: VBoxContainer
var _signature := ""  # (rebuilt only when what's in it changes)


func _init() -> void:
	name = "MomentsView"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	visible = false
	rows = VBoxContainer.new()
	rows.name = "MomentsRows"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rows)


## Shows tonight's replays (TonightsMoments.replays) and the kept clips (its clips()); shared:
## what's been shared (a replay's id or a clip's film file, as text); bar_id: whose films.
func show_moments(replays: Array, clips: Array, shared: Dictionary, bar_id: String) -> void:
	var signature := "%s|%s|%s" % [replays.map(func(r): return r["id"]), clips.map(func(c): return c.get("film", {}).get("file", "")), shared.keys()]
	if signature == _signature:
		return
	_signature = signature
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	rows.add_child(_heading("TONIGHT · 다시 보기", "every replay and trope, the ones that played by themselves too · newest first",
		"다시 보기 (dasi bogi): watch it again; on TV, the instant replay."))
	if replays.is_empty():
		rows.add_child(_quiet("Nothing yet tonight: each replay lands here as it plays, to share later."))
	for r in replays:
		var film := FilmView.new()
		var frames: Array = []
		for beat in (r["kept"] as Dictionary).get("beats", []).slice(0, 1):
			var pngs: Array = beat.get("png", [])
			var crop: Rect2i = beat.get("crop", Rect2i())
			@warning_ignore("integer_division")
			var step := maxi(1, pngs.size() / THUMB_FRAMES)
			for k in range(0, pngs.size(), step):
				var image := Image.new()
				image.load_png_from_buffer(pngs[k])
				frames.append(image.get_region(crop.intersection(Rect2i(Vector2i.ZERO, image.get_size()))))
		if frames.is_empty() and r.get("picture") is Image:
			frames.append(r["picture"])
		film.setup(frames, 12)
		var what := "%s · %s%s" % [str(r["title"]), str(r["at"]), "  · played by itself" if bool(r.get("by_itself", false)) else ""]
		var said := str(r["line"]) if str(r["line"]) != "" else str(r.get("caption", ""))
		var id := int(r["id"])
		rows.add_child(_row("MomentReplay%d" % id, film, "%d:%02d" % [floori(float(r["seconds"]) / 60.0), int(float(r["seconds"])) % 60], what, said,
			shared.has(str(id)), func(): share_replay.emit(id), func(): watch_replay.emit(id)))
	rows.add_child(_heading("클립 · CLIPS", "the ones the show kept: tonight's at 3am, then the nights before", "클립 (keullip): clips, the short cuts a show puts out online."))
	var any_clip := false
	for clip in clips:
		var film := FilmView.from_kept(bar_id, clip.get("film", {}))
		if film == null:
			continue
		any_clip = true
		var who := Names.given_name(str(clip.get("speaker", "")))
		var what := "%s · ★ %s" % [str(clip.get("tag", "")), PinCut.views_text(clip)]
		var file := str(clip.get("film", {}).get("file", ""))
		var kept_clip: Dictionary = clip
		rows.add_child(_row("MomentClip%d" % rows.get_child_count(), film, PinCut.length_text(clip), what, "%s: «%s»" % [who, str(clip.get("text", ""))], shared.has(file),
			func(): share_clip.emit(kept_clip), func(): watch_clip.emit(kept_clip)))
	if not any_clip:
		rows.add_child(_quiet("None yet: the clips come at 3am, from your pins."))


func _heading(words: String, note: String, tip: String) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := Ktv.label(words, 15, Ktv.ORANGE)
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.tooltip_text = Text.tip(tip)
	line.add_child(title)
	line.add_child(Ktv.label(note, 13, Ktv.MUTED))
	return line


func _quiet(words: String) -> Label:
	var label := Ktv.label(words, 14, Ktv.MUTED)
	label.name = "MomentsNone"
	return label


## A row: its moment on the left (▶ and its length, Share ▸ or Saved ✓ on its corner; a click on
## it plays it again), what it was over the line beside it.
func _row(kind: String, film: FilmView, length: String, what: String, said: String, done: bool, press: Callable, open: Callable) -> Control:
	var row := HBoxContainer.new()
	row.name = kind
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var thumb := Control.new()
	thumb.custom_minimum_size = THUMB
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	film.name = "Film"
	film.size = THUMB
	film.hover_plays = true
	film.mouse_filter = Control.MOUSE_FILTER_STOP
	film.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	film.tooltip_text = Text.tip("Click to watch it again, on TV over the tent (the night held while it plays).")
	film.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			open.call())
	thumb.add_child(film)
	var play := Ktv.label("▶ " + length, 11, Ktv.CREAM)
	play.add_theme_stylebox_override("normal", Ktv.pill(RED, 3, 0, 4, false))
	play.position = Vector2(4, 4)
	thumb.add_child(play)
	var button := Button.new()
	button.name = "MomentShare"
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 11)
	button.text = "Saved ✓" if done else "Share ▸"
	button.disabled = done
	button.add_theme_color_override("font_disabled_color", GOOD)
	button.tooltip_text = Text.tip("Saves this moment, with the game's mark on it, as a video with its sound and a picture, wide and vertical, to post: into your Downloads folder (KTBT), a folder of its own.")
	button.pressed.connect(func():
		button.disabled = true
		button.text = "Saved ✓"
		press.call())
	thumb.add_child(button)
	button.reset_size()
	button.position = THUMB - button.get_combined_minimum_size() - Vector2(3, 3)
	row.add_child(thumb)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := RichTextLabel.new()
	top.name = "MomentWhat"
	top.bbcode_enabled = true
	top.fit_content = true
	top.scroll_active = false
	top.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_theme_font_size_override("normal_font_size", 13)
	top.add_theme_color_override("default_color", Ktv.YELLOW)
	top.text = Glossary.explain_hangul(Text.esc(what))
	words.add_child(top)
	var line := Ktv.label(said, 14, Ktv.CREAM)
	line.name = "MomentLine"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(300, 0)
	words.add_child(line)
	row.add_child(words)
	return row
