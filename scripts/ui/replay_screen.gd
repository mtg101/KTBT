extends Control
## The instant replay on TV (다시 보기 ▸ REPLAY: docs/mockups/replay.html): over the tent, dimmed
## and held behind it, letterboxed; the recorder's frames (bar/recorder.gd) of a big moment played
## again slowed and close on whoever it's about, at whole art pixels; the title card slammed in, the
## moment's Hangul big over it and the line under; a bar running down and Skip ▸. A triple replay
## plays its beats one after another, closer each time, each with its caption. Plays itself;
## Skip (or a click anywhere) ends it. bar/replays.gd decides when and what (rules/replays.gd).

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Replays = preload("res://scripts/rules/replays.gd")

signal finished(skipped: bool)

const SIZE := Vector2(1920, 1080)
const FRAME_AT := Vector2(400, 150)  # the replay's frame on screen (Replays.SCREEN big)
const BARS := 90.0  # the letterbox bars' height

var time_scale := 1.0  # (tests: < 1 plays it quicker)
var beats: Array = []  # Replays.beats: {"frames", "crop", "caption"}
var frame_seconds := 0.1  # each frame's time on screen (Replays.frame_seconds)
var picture: TextureRect
var caption: Label
var line: Label
var tag: Label  # ×0.5 슬로우, and the beat (2/3) for a triple
var title: PanelContainer
var bar_fill: ColorRect
var skip: Button
var played := 0  # frames shown so far (all the beats')
var _beat := -1
var _frame := -1
var _elapsed := 0.0
var _total := 0
var _done := false


## Builds it: beat_list from Replays.beats, fps the recorder's, who and said for the line under it
## ("" for none), at: the moment's time on the night's clock, in words ("01:12").
func setup(beat_list: Array, fps: int, who: String, said: String, at: String) -> void:
	beats = beat_list
	frame_seconds = Replays.frame_seconds(fps)
	for beat in beats:
		_total += (beat["frames"] as Array).size()
	name = "ReplayScreen"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP  # (a click anywhere skips it, and nothing behind it takes one)
	z_index = 50
	var dim := ColorRect.new()  # the tent dimmed behind it, held
	dim.size = SIZE
	dim.color = Color(Ktv.BACKGROUND, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	for bar_y in [0.0, SIZE.y - BARS]:  # letterbox bars, as the other TV moments
		var bar := ColorRect.new()
		bar.position = Vector2(0, bar_y)
		bar.size = Vector2(SIZE.x, BARS)
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
	var border := Panel.new()  # the frame's yellow edge
	var edge := StyleBoxFlat.new()
	edge.bg_color = Ktv.PANEL
	edge.border_color = Ktv.YELLOW
	edge.set_border_width_all(4)
	edge.set_corner_radius_all(4)
	border.add_theme_stylebox_override("panel", edge)
	border.position = FRAME_AT - Vector2(4, 4)
	border.size = Vector2(Replays.SCREEN) + Vector2(8, 8)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(border)
	picture = TextureRect.new()
	picture.name = "ReplayPicture"
	picture.position = FRAME_AT
	picture.size = Vector2(Replays.SCREEN)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # (whole art pixels, crisp)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picture)
	caption = Ktv.label("", 96, Color.WHITE, 22, Ktv.INK)
	caption.name = "ReplayCaption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(FRAME_AT.x, FRAME_AT.y + 410)
	caption.size = Vector2(Replays.SCREEN.x, 130)
	caption.pivot_offset = caption.size / 2
	caption.rotation = -0.035
	caption.mouse_filter = Control.MOUSE_FILTER_PASS  # (its hover: the Hangul's meaning)
	add_child(caption)
	line = Ktv.label(("%s «%s»" % [who.to_upper(), said]) if said != "" else "", 24, Ktv.CREAM, 6, Ktv.INK)
	line.name = "ReplayLine"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.position = Vector2(FRAME_AT.x + 40, FRAME_AT.y + Replays.SCREEN.y - 64)
	line.size = Vector2(Replays.SCREEN.x - 80, 40)
	add_child(line)
	tag = Ktv.label("", 18, Color("7ec8ff"), 6, Ktv.INK)
	tag.name = "ReplayTag"
	tag.position = FRAME_AT + Vector2(Replays.SCREEN.x - 260, 16)
	tag.size = Vector2(240, 30)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag.mouse_filter = Control.MOUSE_FILTER_PASS
	tag.tooltip_text = Text.tip("슬로우 (seullou): slow motion, at half speed")
	add_child(tag)
	var clock := Ktv.label(at, 16, Ktv.MUTED, 4, Ktv.INK)
	clock.name = "ReplayClock"
	clock.position = FRAME_AT + Vector2(Replays.SCREEN.x - 260, 48)
	clock.size = Vector2(240, 26)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(clock)
	title = PanelContainer.new()  # 다시 보기 ▸ REPLAY, slammed in
	title.name = "ReplayTitle"
	title.add_theme_stylebox_override("panel", Ktv.pill(Ktv.YELLOW, 8, 4, 22))
	title.position = Vector2(FRAME_AT.x - 60, FRAME_AT.y - 40)
	title.rotation = -0.07
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.tooltip_text = Text.tip(Replays.MEANS)
	title.add_child(Ktv.label(Replays.TITLE, 44, Ktv.INK))
	add_child(title)
	var bar_back := ColorRect.new()  # the bar running down, and Skip ▸ beside it
	bar_back.position = Vector2(FRAME_AT.x, FRAME_AT.y + Replays.SCREEN.y + 28)
	bar_back.size = Vector2(Replays.SCREEN.x - 120, 6)
	bar_back.color = Color("2a2848")
	bar_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar_back)
	bar_fill = ColorRect.new()
	bar_fill.name = "ReplayBar"
	bar_fill.position = bar_back.position
	bar_fill.size = Vector2(0, 6)
	bar_fill.color = Ktv.YELLOW
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar_fill)
	skip = Button.new()
	skip.name = "ReplaySkip"
	skip.text = "Skip ▸"
	skip.focus_mode = Control.FOCUS_NONE
	skip.custom_minimum_size = Vector2(100, 40)
	skip.position = Vector2(FRAME_AT.x + Replays.SCREEN.x - 100, FRAME_AT.y + Replays.SCREEN.y + 12)
	skip.pressed.connect(end.bind(true))
	add_child(skip)
	_next_beat()
	_slam(title, -0.07)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		end(true)


func _process(delta: float) -> void:
	if _done or beats.is_empty():
		return
	_elapsed += delta / maxf(time_scale, 0.0001)
	var step := int(_elapsed / frame_seconds)
	var frames: Array = beats[_beat]["frames"]
	if step >= frames.size():
		if _beat + 1 >= beats.size():
			end(false)
			return
		_next_beat()
		return
	if step != _frame:
		_show(step)


## Done (the end, or Skip): says so and frees itself.
func end(skipped: bool) -> void:
	if _done:
		return
	_done = true
	finished.emit(skipped)
	queue_free()


## The beat now showing (0 on), and how many there are.
func beat_now() -> int:
	return _beat


func _next_beat() -> void:
	_beat += 1
	_elapsed = 0.0
	_frame = -1
	var beat: Dictionary = beats[_beat]
	caption.text = str(beat["caption"])
	caption.tooltip_text = Text.tip(Glossary.hangul_tips(caption.text)) if caption.text != "" else ""
	tag.text = "×%.1f 슬로우" % Replays.SLOW + ("  ·  %d/%d" % [_beat + 1, beats.size()] if beats.size() > 1 else "")
	caption.add_theme_font_size_override("font_size", 84 + 18 * _beat)  # (louder each time, in a triple)
	_slam(caption, -0.035)
	_show(0)


func _show(step: int) -> void:
	_frame = step
	var frames: Array = beats[_beat]["frames"]
	if frames.is_empty():
		return
	var image: Image = frames[clampi(step, 0, frames.size() - 1)]
	var crop: Rect2i = beats[_beat]["crop"]
	picture.texture = ImageTexture.create_from_image(image.get_region(crop.intersection(Rect2i(Vector2i.ZERO, image.get_size()))))
	played += 1
	bar_fill.size.x = (Replays.SCREEN.x - 120) * minf(float(played) / maxf(float(_total), 1.0), 1.0)


## Slams onto the screen: from big and tilted, down to size (as the recap's title card).
func _slam(node: Control, tilt: float) -> void:
	if node.size.x > 0.0:
		node.pivot_offset = node.size / 2
	node.scale = Vector2(1.6, 1.6)
	node.rotation = tilt - 0.08
	var tween := create_tween()
	tween.tween_property(node, "scale", Vector2.ONE, 0.25 * time_scale).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "rotation", tilt, 0.25 * time_scale)
