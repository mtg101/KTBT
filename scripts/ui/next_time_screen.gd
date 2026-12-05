extends Control
## 3am: the next-episode teaser (다음 회 예고, rules/next_time.gd; the mockup's
## docs/mockups/3am-teaser.html). Over the whole window, letterboxed, as K-TV ends an episode:
## first a title card slams in (다음 회 예고 · NEXT TIME ON …), then the clips of tonight's cut
## one at a time, big in the middle (a face, or its real seconds where its film's held: Stage 4;
## who, their words: a TV frame, nothing to click),
## then the narrator's line and "TOMORROW NIGHT, ON …", and it goes on by itself, as
## "Previously on…" does (Skip ▸ ends it; with waits on, it'd wait at the end for a click). A bait teaser has a 🎣 tag in the corner only the PD sees. The
## narrator's line comes in when the AI has it (set_line); if it hasn't by the time the clips
## are done, the game's own goes in. Like "Previously on…", though not the same: each thing comes
## on with a hit (the title card slammed down with a white flash and dun-dun-DUN, each clip
## whooshed in, tilted, with a flash and a jolt, the line slammed down to a pop), the stings
## played by sting. Emits finished once.

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const Names = preload("res://scripts/rules/names.gd")
const NextTime = preload("res://scripts/rules/next_time.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")

signal finished

const SCREEN := Vector2(1920, 1080)
const FRAME := Vector2(1000, 560)
const FACE := Vector2(224, 280)
const FILM := Vector2(640, 360)  # a clip's film in its place, its real seconds (Stage 4's videos: docs/mockups/videos.html, 3)
const TITLE_SECONDS := 1.8  # the title card, before the clips
const LINE_WAIT := 1.5  # after the clips, how long the AI's line is waited for before the game's own

var time_scale := 1.0  # (tests and batches run it faster)
var sting := Callable()  # plays a sound sting by name (the bar's Ambience.cue)
var stings: Array = []  # the stings played, in order (for the tests and the log)
var waits := false  # wait for a click at the end (no: it plays itself, as "Previously on…" does; the user, 2 Dec)
var clips_shown: Array = []  # the clips, as played
var clip_now := -1  # the clip on screen
var title_card: Control
var frame: PanelContainer
var line_label: Label
var bait_tag: Label
var button: Button  # Skip ▸
var line := ""  # the narrator's line as shown
var line_by := ""  # "ai" or "game"
var skipped := false
var at_end := false
var _fallback := ""
var _done := false
var _face: TextureRect
var film: FilmView  # the clip's film, while one's on (none: its face)
var _who: Label
var _said: Label
var _time: Label
var _count: Label
var _heading: Control
var _tomorrow: Label
var _flash: ColorRect
var _stage: Control  # everything that jolts


func _init() -> void:
	name = "NextTimeScreen"
	size = SCREEN
	mouse_filter = Control.MOUSE_FILTER_STOP  # (the tent behind takes no clicks while it's up)
	z_index = 30


## Shows it and plays it. clips: [{"speaker", "shown" (the words as played), "at", "face" (a
## Texture2D, or null)}]; tag: the episode's ("S1 · EP 5"); fallback: the game's own line.
func play(clips: Array, tag: String, bar_name: String, bait: bool, fallback: String) -> void:
	_fallback = fallback
	clips_shown = clips.duplicate()
	var back := ColorRect.new()
	back.color = Color("0b0a18")
	back.size = SCREEN
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	for y in [0.0, SCREEN.y - 70.0]:  # (letterboxed, as on TV)
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.position = Vector2(0, y)
		bar.size = Vector2(SCREEN.x, 70)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
	_stage = Control.new()
	_stage.size = SCREEN
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_build_title(tag, bar_name)
	_build_clips(tag)
	line_label = Ktv.label("", 44, Ktv.CREAM, 6)
	line_label.name = "NextTimeLine"
	line_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line_label.position = Vector2(260, 380)
	line_label.size = Vector2(SCREEN.x - 520, 200)
	line_label.modulate.a = 0.0
	_stage.add_child(line_label)
	_tomorrow = Ktv.label("TOMORROW NIGHT, ON %s" % bar_name.to_upper(), 26, Ktv.PINK, 4)
	_tomorrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tomorrow.position = Vector2(0, 620)
	_tomorrow.size = Vector2(SCREEN.x, 40)
	_tomorrow.visible = false
	_stage.add_child(_tomorrow)
	_flash = ColorRect.new()
	_flash.color = Color.WHITE
	_flash.size = SCREEN
	_flash.modulate.a = 0.0
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	button = Button.new()
	button.name = "NextTimeButton"
	button.text = "Skip  ▸"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(260, 52)
	button.position = Vector2(SCREEN.x - 320, SCREEN.y - 150)
	button.pressed.connect(_on_button)
	add_child(button)
	if bait:
		bait_tag = Ktv.label("🎣 낚시 · BAIT", 14, Ktv.INK)
		bait_tag.name = "NextTimeBait"
		bait_tag.add_theme_stylebox_override("normal", Ktv.pill(Color("7ec8ff"), 3, 0, 10, false))
		bait_tag.position = Vector2(SCREEN.x - 220, 90)
		bait_tag.mouse_filter = Control.MOUSE_FILTER_PASS
		bait_tag.tooltip_text = Text.tip("낚시 예고 (naksi yego): a bait teaser, misleading on purpose. Only you see this tag; tomorrow's \"Previously on…\" owns up (낚시 인정).")
		add_child(bait_tag)
	Ambience.screen("screen_tape", "3am: the next-episode teaser")
	# The title card, slammed down: a flash, a jolt, dun-dun-DUN.
	_slam(title_card, -0.03, 1.8)
	_hit("dun")
	await _wait(TITLE_SECONDS)
	if _done or at_end:
		return
	title_card.visible = false
	_heading.visible = true
	frame.visible = true
	for k in clips_shown.size():
		if _done or at_end:
			return
		_show_clip(k)
		await _wait(NextTime.CLIP_SECONDS)
	if _done or at_end:
		return
	if line == "":
		await _wait(LINE_WAIT)
	if _done or at_end:
		return
	await _to_end()


## The end: the line (the game's own if the AI's isn't in), TOMORROW NIGHT, then the click to
## go on (or on by itself, with waits off).
func _to_end() -> void:
	if at_end or _done:
		return
	at_end = true
	title_card.visible = false
	frame.visible = false
	_heading.visible = true
	if line == "":
		_put_line(_fallback, "game")
	_slam(line_label, 0.0, 1.5)
	_hit("pop")
	_tomorrow.visible = true
	button.text = "On to the diary  ▸"
	button.visible = waits
	if not waits:
		await _wait(NextTime.LINE_SECONDS)
		end()


func _on_button() -> void:
	if at_end:
		end()
		return
	skipped = true
	if waits:
		_to_end()
	else:
		end()


## The AI's line, when it arrives: shown if it's still waiting on one, else too late.
func set_line(text: String) -> void:
	if _done or line != "" or text == "":
		return
	_put_line(text, "ai")


func _put_line(text: String, by: String) -> void:
	line = text
	line_by = by
	line_label.text = text
	if at_end:
		create_tween().tween_property(line_label, "modulate:a", 1.0, 0.4 * time_scale)


## Done (the click at the end, or on by itself): emits finished once.
func end() -> void:
	if _done:
		return
	_done = true
	if line == "":
		line = _fallback
		line_by = "game"
	finished.emit()


## The title card: 다음 회 예고, big, and NEXT TIME ON the bar, with the episode's tag.
func _build_title(tag: String, bar_name: String) -> void:
	title_card = VBoxContainer.new()
	title_card.name = "NextTimeTitleCard"
	(title_card as VBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
	(title_card as VBoxContainer).add_theme_constant_override("separation", 18)
	title_card.position = Vector2(0, 330)
	title_card.size = Vector2(SCREEN.x, 400)
	title_card.pivot_offset = title_card.size / 2.0
	title_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(title_card)
	var big := Ktv.label(NextTime.WORD, 110, Ktv.YELLOW, 14)
	big.name = "NextTimeTitle"
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.mouse_filter = Control.MOUSE_FILTER_PASS
	big.tooltip_text = Text.tip("다음 회 예고 (daeum hoe yego): the next episode's preview. Tonight, cut down, as a teaser for the episode that airs as tomorrow's \"Previously on…\".")
	title_card.add_child(big)
	var under := Ktv.label("NEXT TIME ON %s" % bar_name.to_upper(), 44, Ktv.CREAM, 8)
	under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_card.add_child(under)
	var pill := Ktv.label(tag, 20, Ktv.INK)
	pill.add_theme_stylebox_override("normal", Ktv.pill(Ktv.PINK, 3, 0, 12, false))
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_card.add_child(pill)


## The heading while the clips play, and the one frame they play in.
func _build_clips(tag: String) -> void:
	var heading := HBoxContainer.new()
	heading.alignment = BoxContainer.ALIGNMENT_CENTER
	heading.add_theme_constant_override("separation", 18)
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.position = Vector2(0, 100)
	heading.size = Vector2(SCREEN.x, 60)
	heading.visible = false
	_stage.add_child(heading)
	_heading = heading
	heading.add_child(Ktv.label("NEXT TIME · %s" % NextTime.WORD, 40, Ktv.YELLOW, 6))
	var pill := Ktv.label(tag, 16, Ktv.INK)
	pill.add_theme_stylebox_override("normal", Ktv.pill(Ktv.PINK, 3, 0, 10, false))
	heading.add_child(pill)
	frame = PanelContainer.new()
	frame.name = "NextTimeFrame"
	frame.position = (SCREEN - FRAME) / 2.0 + Vector2(0, 30)
	frame.size = FRAME
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.visible = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color("1b1932")
	style.set_corner_radius_all(2)
	frame.add_theme_stylebox_override("panel", style)
	_stage.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(box)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	var rec := Ktv.label("  ● REC", 16, Color("ff4f6d"))
	rec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(rec)
	_time = Ktv.label("", 16, Ktv.MUTED)
	top.add_child(_time)
	_count = Ktv.label("", 16, Ktv.MUTED)
	top.add_child(_count)
	_face = TextureRect.new()
	_face.custom_minimum_size = FACE
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_face.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_face)
	var strip := PanelContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dark := StyleBoxFlat.new()
	dark.bg_color = Color(0.04, 0.035, 0.09, 0.9)
	dark.set_content_margin_all(16)
	strip.add_theme_stylebox_override("panel", dark)
	box.add_child(strip)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(words)
	_who = Ktv.label("", 16, Ktv.YELLOW)
	_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.add_child(_who)
	_said = Ktv.label("", 30, Ktv.CREAM, 4)
	_said.name = "Said"
	_said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_said.custom_minimum_size = Vector2(FRAME.x - 40, 0)
	words.add_child(_said)


## Cuts to clip k: its face, who, their words, when, and "2 / 3".
func _show_clip(k: int) -> void:
	clip_now = k
	var clip: Dictionary = clips_shown[k]
	var face: Variant = clip.get("face", null)
	_face.texture = face if face is Texture2D else null
	if film != null and is_instance_valid(film):
		film.get_parent().remove_child(film)
		film.queue_free()
	film = null
	var held: Dictionary = clip.get("film", {})
	_face.visible = held.is_empty()
	if not held.is_empty():  # (its real seconds, played once, held on its last frame)
		film = FilmView.new()
		film.name = "TeaserFilm"
		film.setup(held["frames"], int(held["fps"]))
		film.custom_minimum_size = FILM
		film.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		film.mouse_filter = Control.MOUSE_FILTER_IGNORE
		film.loop = false
		film.speed = 1.0 / maxf(time_scale, 0.01)
		_face.get_parent().add_child(film)
		_face.get_parent().move_child(film, _face.get_index())
		film.play()
	_who.text = Names.given_name(str(clip.get("speaker", ""))).to_upper()
	_said.text = "«%s»" % str(clip.get("shown", ""))
	var at := int(clip.get("at", -1))
	_time.text = NightRules.clock_text(at) if at >= 0 else ""
	_count.text = "   %d / %d  " % [k + 1, clips_shown.size()]
	_slam(frame, 0.025 if k % 2 == 0 else -0.025, 1.3)  # (whooshed in, tilted one way then the other)
	_hit("whoosh")


## Brought on with a hit: from big and tilted down to size, as the recap's beats are.
func _slam(node: Control, tilt: float, from: float) -> void:
	node.pivot_offset = node.size / 2.0
	node.modulate.a = 1.0
	node.scale = Vector2(from, from)
	node.rotation = tilt - 0.06
	var tween := create_tween()
	tween.tween_property(node, "scale", Vector2.ONE, 0.25 * time_scale).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "rotation", tilt, 0.25 * time_scale)


## The hit as it lands: a white flash, a jolt, and its sting.
func _hit(sound: String) -> void:
	_flash.modulate.a = 0.7
	create_tween().tween_property(_flash, "modulate:a", 0.0, 0.3 * time_scale)
	var jolt := create_tween()
	for k in 5:
		jolt.tween_property(_stage, "position", Vector2(randf_range(-12, 12), randf_range(-8, 8)), 0.035 * time_scale)
	jolt.tween_property(_stage, "position", Vector2.ZERO, 0.05 * time_scale)
	stings.append(sound)
	if sting.is_valid():
		sting.call(sound)


func said_text() -> String:
	return _said.text


func _wait(seconds: float) -> void:
	await get_tree().create_timer(maxf(seconds * time_scale, 0.01)).timeout
