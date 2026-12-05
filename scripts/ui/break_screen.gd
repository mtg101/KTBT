extends Control
## After the break (잠시 후 공개: docs/mockups/mosaic-and-break.html, 3): the show cutting away at the
## height of the night's biggest moment. Laid out as the replay (ui/replay_screen.gd): the tent
## dimmed behind, letterboxed, the moment frozen in the frame with 잠시 후 공개! slammed on it and its
## line cut off; then the break, tonight's sponsor's ad (광고 · CM: its name, its colour, its line).
## Plays itself; Skip ▸ (or a click) ends it. bar/replays.gd plays the moment again after it (the
## reveal) and holds the night all through.

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const Replays = preload("res://scripts/rules/replays.gd")

signal finished(skipped: bool)

const SIZE := Vector2(1920, 1080)
const FRAME_AT := Vector2(400, 150)  # as the replay's
const BARS := 90.0

var time_scale := 1.0  # (tests: < 1 plays it quicker)
var sting := Callable()  # (sound): the sponsor's jingle as the ad comes up
var picture: TextureRect
var caption: Label
var line: Label
var ad: Panel  # the sponsor's ad (hidden until the cut's had its time)
var ad_name: Label
var ad_line: Label
var skip: Button
var skipped := false
var _sponsor := {}
var _elapsed := 0.0
var _on_ad := false
var _done := false


## Builds it: the moment's last frame and the crop on whoever it's about, the line cut off as it
## was said, and tonight's sponsor (Plants.SPONSORS: name, hangul, colour, means, ad).
func setup(frame: Image, crop: Rect2i, cut_line: String, sponsor: Dictionary) -> void:
	_sponsor = sponsor
	name = "BreakScreen"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP  # (a click anywhere skips it)
	z_index = 50
	var dim := ColorRect.new()
	dim.size = SIZE
	dim.color = Color(Ktv.BACKGROUND, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	for bar_y in [0.0, SIZE.y - BARS]:
		var bar := ColorRect.new()
		bar.position = Vector2(0, bar_y)
		bar.size = Vector2(SIZE.x, BARS)
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
	picture = TextureRect.new()
	picture.name = "BreakPicture"
	picture.position = FRAME_AT
	picture.size = Vector2(Replays.SCREEN)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.modulate = Color(0.8, 0.8, 0.85)  # (held, a touch drained)
	if frame != null:
		picture.texture = ImageTexture.create_from_image(frame.get_region(crop.intersection(Rect2i(Vector2i.ZERO, frame.get_size()))))
	add_child(picture)
	caption = Ktv.label(Replays.BREAK_TITLE, 110, Color.WHITE, 24, Ktv.INK)
	caption.name = "BreakTitle"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(FRAME_AT.x, FRAME_AT.y + 180)
	caption.size = Vector2(Replays.SCREEN.x, 150)
	caption.rotation = -0.05
	caption.mouse_filter = Control.MOUSE_FILTER_PASS
	caption.tooltip_text = Text.tip(Replays.BREAK_MEANS)
	add_child(caption)
	line = Ktv.label(cut_line, 24, Ktv.CREAM, 6, Ktv.INK)
	line.name = "BreakLine"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.position = Vector2(FRAME_AT.x + 40, FRAME_AT.y + Replays.SCREEN.y - 64)
	line.size = Vector2(Replays.SCREEN.x - 80, 40)
	add_child(line)
	_build_ad()
	skip = Button.new()
	skip.name = "BreakSkip"
	skip.text = "Skip ▸"
	skip.focus_mode = Control.FOCUS_NONE
	skip.custom_minimum_size = Vector2(100, 40)
	skip.position = Vector2(FRAME_AT.x + Replays.SCREEN.x - 100, FRAME_AT.y + Replays.SCREEN.y + 12)
	skip.pressed.connect(end.bind(true))
	add_child(skip)
	_slam(caption, -0.05)


func _build_ad() -> void:
	var colour := Color(str(_sponsor.get("colour", "a0522d")))
	ad = Panel.new()
	ad.name = "BreakAd"
	var fill := StyleBoxFlat.new()
	fill.bg_color = colour
	ad.add_theme_stylebox_override("panel", fill)
	ad.position = FRAME_AT
	ad.size = Vector2(Replays.SCREEN)
	ad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ad.visible = false
	add_child(ad)
	var ink := Ktv.INK if colour.get_luminance() > 0.55 else Ktv.CREAM
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", Ktv.pill(Ktv.CREAM, 6, 3, 10))
	tag.position = Vector2(24, 20)
	tag.mouse_filter = Control.MOUSE_FILTER_PASS
	tag.tooltip_text = Text.tip("광고 (gwanggo): an advertisement: a word from tonight's sponsor.")
	tag.add_child(Ktv.label(Replays.BREAK_AD_TAG, 18, Ktv.INK))
	ad.add_child(tag)
	var hangul := Ktv.label(str(_sponsor.get("hangul", "")), 96, ink, 0, Ktv.INK)
	hangul.name = "AdHangul"
	hangul.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hangul.position = Vector2(0, 170)
	hangul.size = Vector2(Replays.SCREEN.x, 130)
	hangul.mouse_filter = Control.MOUSE_FILTER_PASS
	hangul.tooltip_text = Text.tip("%s %s: %s." % [_sponsor.get("hangul", ""), _sponsor.get("name", ""), _sponsor.get("means", "")])
	ad.add_child(hangul)
	ad_name = Ktv.label(str(_sponsor.get("name", "")).to_upper(), 30, ink, 0, Ktv.INK)
	ad_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ad_name.position = Vector2(0, 310)
	ad_name.size = Vector2(Replays.SCREEN.x, 40)
	ad.add_child(ad_name)
	ad_line = Ktv.label(str(_sponsor.get("ad", "")), 34, ink, 0, Ktv.INK)
	ad_line.name = "AdLine"
	ad_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ad_line.position = Vector2(0, 400)
	ad_line.size = Vector2(Replays.SCREEN.x, 50)
	ad.add_child(ad_line)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		end(true)


func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta / maxf(time_scale, 0.0001)
	if not _on_ad and _elapsed >= Replays.BREAK_CUT_SECONDS:
		show_ad()
	elif _on_ad and _elapsed >= Replays.BREAK_CUT_SECONDS + Replays.BREAK_AD_SECONDS:
		end(false)


## The break: the frozen moment gives way to the sponsor's ad.
func show_ad() -> void:
	_on_ad = true
	ad.visible = true
	caption.visible = false
	line.visible = false
	if sting.is_valid():
		sting.call("sponsor")


## Whether the ad's up.
func on_ad() -> bool:
	return _on_ad


## Done (the end, or Skip): says so and frees itself.
func end(was_skipped: bool) -> void:
	if _done:
		return
	_done = true
	skipped = was_skipped
	finished.emit(was_skipped)
	queue_free()


func _slam(node: Control, tilt: float) -> void:
	if node.size.x > 0.0:
		node.pivot_offset = node.size / 2
	node.scale = Vector2(1.6, 1.6)
	node.rotation = tilt - 0.08
	var tween := create_tween()
	tween.tween_property(node, "scale", Vector2.ONE, 0.25 * time_scale).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "rotation", tilt, 0.25 * time_scale)
