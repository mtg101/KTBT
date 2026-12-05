extends Control
## The instant replay on TV (다시 보기 ▸ REPLAY: docs/mockups/replay.html), and the camera's tropes
## played the same way (docs/mockups/replay-tropes.html: the first bite, a freeze, the reaction box,
## rewind, CCTV, the pupil earthquake, the cookie): over the tent, dimmed and held behind it, letterboxed; the recorder's frames
## (bar/recorder.gd) of a moment played again close on whoever it's about, at whole art pixels; the
## title card slammed in, the moment's Hangul big over it and the line under; a bar running down and
## Skip ▸. Its beats play one after another (a triple's, closer each time), each at its own speed,
## backwards for the tape rewinding, held frozen and greyed for a freeze, in black and white for
## CCTV, with the listener's face in a box for the reaction cam. Plays itself; Skip (or a click
## anywhere) ends it. bar/replays.gd decides when and what (rules/replays.gd).

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Replays = preload("res://scripts/rules/replays.gd")

signal finished(skipped: bool)

const SIZE := Vector2(1920, 1080)
const FRAME_AT := Vector2(400, 150)  # the replay's frame on screen (Replays.SCREEN big)
const BARS := 90.0  # the letterbox bars' height
const PINK := Color("ff7eb6")
## The picture's looks: greyed (a freeze held, CCTV), grain (CCTV), VHS lines (the tape rewinding),
## the quake (the pupil earthquake: shaking, with two ghosts of it either side).
const LOOK := """
shader_type canvas_item;
uniform float grey = 0.0;
uniform float grain = 0.0;
uniform float vhs = 0.0;
uniform float quake = 0.0;
float noise(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	float band = step(0.9, fract(uv.y * 5.0 - TIME * 2.5)) * vhs;
	uv.x += band * 0.025;
	float t = floor(TIME * 24.0);
	uv += (vec2(noise(vec2(t, 1.0)), noise(vec2(t, 2.0))) - 0.5) * 0.05 * quake;
	vec4 c = texture(TEXTURE, uv);
	c.rgb = mix(c.rgb, texture(TEXTURE, uv + vec2(0.04, 0.0)).rgb, 0.3 * quake);
	c.rgb = mix(c.rgb, texture(TEXTURE, uv - vec2(0.03, 0.02)).rgb, 0.22 * quake);
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(l), grey);
	c.rgb += (noise(floor(FRAGCOORD.xy / 3.0) + vec2(TIME * 37.0, TIME * 11.0)) - 0.5) * grain;
	c.rgb += step(0.96, fract(uv.y * 40.0 + TIME * 6.0)) * 0.18 * vhs + band * 0.12;
	COLOR = c;
}
"""

var time_scale := 1.0  # (tests: < 1 plays it quicker)
var sting := Callable()  # (sound): a sound as a freeze's stamp lands (bar/replays.gd's)
var beats: Array = []  # Replays.trope_beats: {"frames", "crop", "caption"} and the rest
var fps := 24
var trope := "replay"
var picture: TextureRect
var caption: Label
var line: Label
var tag: Label  # ×0.5 슬로우, and the beat (2/3) for a triple; ◀◀ REW, ● REC
var title: PanelContainer
var bar_fill: ColorRect
var skip: Button
var box: TextureRect  # the reaction box: the listener's face (hidden when a beat has none)
var box_name: Label
var stamp: PanelContainer  # 정지, slammed on a freeze
var cctv: Control  # CCTV's camera words over the picture (hidden for anything else)
var sparkle: Control  # the first bite's steam and sparkle
var share := Callable()  # (aired: Dictionary): Share ▸, beside Skip ▸ (bar/share.gd's), if given before setup
var share_button: Button
var who_shown := ""  # whose moment, as named on screen
var at_text := ""  # the time it was, as on screen
var _shown_image: Image  # the picture now showing (its art pixels), for Share ▸
var _box_image: Image  # ...and the reaction box's
var played := 0  # frames shown so far (all the beats')
var _look: ShaderMaterial
var _beat := -1
var _frame := -1
var _elapsed := 0.0
var _total := 0
var _held := false
var _done := false


## Builds it: beat_list from Replays.trope_beats, the recorder's fps, who and said for the line
## under it ("" for none), at: the moment's time on the night's clock, in words ("01:12"). As its
## trope needs (extra): "line" (the line under it instead: a narrator's, or what it was), "box_name"
## (whose face is in the reaction box), "timestamp" (CCTV's).
func setup(beat_list: Array, frames_per_second: int, who: String, said: String, at: String, which: String = "replay", extra: Dictionary = {}) -> void:
	beats = beat_list
	fps = frames_per_second
	trope = which if Replays.TROPES.has(which) else "replay"
	who_shown = who
	at_text = at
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
	add_child(_edged(FRAME_AT, Vector2(Replays.SCREEN), Ktv.YELLOW, 4))  # the frame's yellow edge
	picture = TextureRect.new()
	picture.name = "ReplayPicture"
	picture.position = FRAME_AT
	picture.size = Vector2(Replays.SCREEN)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # (whole art pixels, crisp)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_look = ShaderMaterial.new()
	_look.shader = Shader.new()
	_look.shader.code = LOOK
	picture.material = _look
	add_child(picture)
	_build_box(str(extra.get("box_name", "")))
	_build_cctv(str(extra.get("timestamp", "")))
	_build_sparkle()
	caption = Ktv.label("", 96, Color.WHITE, 22, Ktv.INK)
	caption.name = "ReplayCaption"
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(FRAME_AT.x, FRAME_AT.y + 410)
	caption.size = Vector2(Replays.SCREEN.x, 130)
	caption.pivot_offset = caption.size / 2
	caption.rotation = -0.035
	caption.mouse_filter = Control.MOUSE_FILTER_PASS  # (its hover: the Hangul's meaning)
	add_child(caption)
	var under := str(extra["line"]) if extra.has("line") else (("%s «%s»" % [who.to_upper(), said]) if said != "" else "")
	line = Ktv.label(under, 24, Ktv.CREAM, 6, Ktv.INK)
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
	tag.tooltip_text = Text.tip("슬로우 (seullou): slow motion")
	add_child(tag)
	var clock := Ktv.label(at, 16, Ktv.MUTED, 4, Ktv.INK)
	clock.name = "ReplayClock"
	clock.position = FRAME_AT + Vector2(Replays.SCREEN.x - 260, 48)
	clock.size = Vector2(240, 26)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clock.visible = trope != "cctv"  # (CCTV has its own timestamp)
	add_child(clock)
	stamp = PanelContainer.new()  # 정지, for a freeze
	stamp.name = "ReplayStamp"
	var stamp_edge := StyleBoxFlat.new()
	stamp_edge.bg_color = Color(PINK, 0.18)
	stamp_edge.border_color = PINK
	stamp_edge.set_border_width_all(6)
	stamp_edge.set_corner_radius_all(6)
	stamp_edge.set_content_margin_all(14)
	stamp.add_theme_stylebox_override("panel", stamp_edge)
	stamp.add_child(Ktv.label(Replays.FREEZE_STAMP, 72, PINK, 8, Ktv.INK))
	stamp.position = FRAME_AT + Vector2(Replays.SCREEN.x - 330, 70)
	stamp.rotation = 0.12
	stamp.visible = false
	stamp.mouse_filter = Control.MOUSE_FILTER_PASS
	stamp.tooltip_text = Text.tip(str(Replays.TROPES["freeze"]["means"]))
	add_child(stamp)
	title = PanelContainer.new()  # the title card, slammed in
	title.name = "ReplayTitle"
	title.add_theme_stylebox_override("panel", Ktv.pill(Ktv.YELLOW, 8, 4, 22))
	title.position = Vector2(FRAME_AT.x - 60, FRAME_AT.y - 40)
	title.rotation = -0.07
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.tooltip_text = Text.tip(str(Replays.TROPES[trope]["means"]))
	title.add_child(Ktv.label(str(Replays.TROPES[trope]["title"]), 44, Ktv.INK))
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
	if share.is_valid():  # (saves what's showing, branded; the replay plays on: docs/mockups/share.html, 4)
		share_button = Button.new()
		share_button.name = "ReplayShare"
		share_button.text = "Share ▸"
		share_button.focus_mode = Control.FOCUS_NONE
		share_button.custom_minimum_size = Vector2(110, 40)
		share_button.position = skip.position - Vector2(122, 0)
		share_button.tooltip_text = Text.tip("Saves this moment as it aired, with the game's mark on it, wide and vertical, to post: into your Downloads folder (KTBT). The replay plays on.")
		share_button.pressed.connect(_share_now)
		add_child(share_button)
	_next_beat()
	_slam(title, -0.07)


## A panel's edge round a rect (outside it by width).
func _edged(at: Vector2, rect_size: Vector2, colour: Color, width: int) -> Panel:
	var border := Panel.new()
	var edge := StyleBoxFlat.new()
	edge.bg_color = Ktv.PANEL
	edge.border_color = colour
	edge.set_border_width_all(width)
	edge.set_corner_radius_all(4)
	border.add_theme_stylebox_override("panel", edge)
	border.position = at - Vector2(width, width)
	border.size = rect_size + Vector2(width, width) * 2
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return border


## The reaction box: in the frame's top right, pink-edged, whose face under it.
func _build_box(whose: String) -> void:
	var at := FRAME_AT + Vector2(Replays.SCREEN.x - Replays.BOX_SCREEN.x - 28, 88)  # (under the speed's tag and the clock)
	var holder := Control.new()
	holder.name = "ReplayBox"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_edged(at, Vector2(Replays.BOX_SCREEN), PINK, 4))
	box = TextureRect.new()
	box.position = at
	box.size = Vector2(Replays.BOX_SCREEN)
	box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box.stretch_mode = TextureRect.STRETCH_SCALE
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(box)
	box_name = Ktv.label(whose.to_upper(), 16, Ktv.INK)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", Ktv.pill(PINK, 6, 2, 10))
	pill.add_child(box_name)
	pill.position = at + Vector2(Replays.BOX_SCREEN.x - 150, Replays.BOX_SCREEN.y - 14)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(pill)
	holder.visible = false
	add_child(holder)


## CCTV's words over the picture: the camera's number, ● REC, the timestamp, 관찰카메라.
func _build_cctv(timestamp: String) -> void:
	cctv = Control.new()
	cctv.name = "ReplayCctv"
	cctv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cam := Ktv.label("CAM 02", 30, Color.WHITE, 6, Color.BLACK)
	cam.position = FRAME_AT + Vector2(28, 70)
	cctv.add_child(cam)
	var rec := Ktv.label("● REC", 30, Color("ff4f6d"), 6, Color.BLACK)
	rec.name = "Rec"
	rec.position = FRAME_AT + Vector2(Replays.SCREEN.x - 300, 70)
	cctv.add_child(rec)
	var when := Ktv.label(timestamp, 28, Color.WHITE, 6, Color.BLACK)
	when.name = "Timestamp"
	when.position = FRAME_AT + Vector2(Replays.SCREEN.x - 420, Replays.SCREEN.y - 60)
	cctv.add_child(when)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", Ktv.pill(PINK, 6, 2, 10))
	pill.add_child(Ktv.label(Replays.CCTV_CAPTION, 24, Color.WHITE))
	pill.position = FRAME_AT + Vector2(28, Replays.SCREEN.y - 64)
	pill.mouse_filter = Control.MOUSE_FILTER_PASS
	pill.tooltip_text = Text.tip(str(Replays.TROPES["cctv"]["means"]))
	cctv.add_child(pill)
	cctv.visible = false
	add_child(cctv)


## The first bite's steam rising and three sparkles, low in the frame round the face.
func _build_sparkle() -> void:
	sparkle = Control.new()
	sparkle.name = "ReplaySparkle"
	sparkle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var centre := FRAME_AT + Vector2(Replays.SCREEN) / 2
	for k in 3:
		var star := Ktv.label("✦" if k != 1 else "✧", 44, Color("fff4e0"), 4, Ktv.INK)
		star.position = centre + Vector2(-140 + 110 * k, 120 - 30 * (k % 2))
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sparkle.add_child(star)
		var twinkle := star.create_tween().set_loops()
		twinkle.tween_property(star, "modulate:a", 0.25, 0.35 + 0.1 * k)
		twinkle.tween_property(star, "modulate:a", 1.0, 0.35 + 0.1 * k)
	for k in 3:
		var wisp := ColorRect.new()
		wisp.color = Color(1, 1, 1, 0.5)
		wisp.size = Vector2(6, 70)
		wisp.position = centre + Vector2(-60 + 40 * k, 40)
		wisp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sparkle.add_child(wisp)
		var rise := wisp.create_tween().set_loops()
		rise.tween_property(wisp, "position:y", centre.y - 60, 1.2 + 0.2 * k).from(centre.y + 40)
		rise.parallel().tween_property(wisp, "modulate:a", 0.0, 1.2 + 0.2 * k).from(1.0)
	sparkle.visible = false
	add_child(sparkle)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		end(true)


func _process(delta: float) -> void:
	if _done or beats.is_empty():
		return
	_elapsed += delta / maxf(time_scale, 0.0001)
	var beat: Dictionary = beats[_beat]
	var frames: Array = beat["frames"]
	var step := int(_elapsed / Replays.frame_seconds(fps, float(beat.get("speed", Replays.SLOW))))
	if step >= frames.size():
		var hold := float(beat.get("hold", 0.0))
		if hold > 0.0 and not _held:
			_freeze(beat)
		if hold > 0.0 and _elapsed < frames.size() * Replays.frame_seconds(fps, float(beat.get("speed", Replays.SLOW))) + hold:
			return
		if _beat + 1 >= beats.size():
			end(false)
			return
		_next_beat()
		return
	if step != _frame:
		_show(step)


## Share ▸: what's showing handed over to be saved (once); the replay plays on.
func _share_now() -> void:
	share_button.disabled = true
	share_button.text = "Saved ✓"
	share.call(aired())


## What's on screen now, as it aired: {"picture": its art pixels, "material": its look, "title",
## "caption", "line", "at", "who", "trope", "stamp" (a freeze's, or ""), "box" and "box_name"
## (the reaction box's face, while it's up), "beats" and "fps" (the whole of it, for its video)}.
func aired() -> Dictionary:
	var parts := {"picture": _shown_image, "material": _look.duplicate() if _look != null else null, "title": str(Replays.TROPES[trope]["title"]),
		"caption": caption.text if caption != null else "", "line": line.text if line != null else "", "at": at_text, "who": who_shown, "trope": trope,
		"stamp": Replays.FREEZE_STAMP if _held and stamp != null and stamp.visible else "", "box": null, "box_name": "",
		"beats": beats, "fps": fps, "id": int(get_meta("moment", 0)), "sound": get_meta("sound", {})}  # (the whole replay, for its video; its id, for the Moments tab)
	if box != null and box.get_parent().visible and _box_image != null:
		parts["box"] = _box_image
		parts["box_name"] = box_name.text
	return parts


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


## Whether a freeze is held now.
func frozen() -> bool:
	return _held


func _next_beat() -> void:
	_beat += 1
	_elapsed = 0.0
	_frame = -1
	_held = false
	var beat: Dictionary = beats[_beat]
	caption.text = str(beat["caption"])
	caption.tooltip_text = Text.tip(Glossary.hangul_tips(caption.text)) if caption.text != "" else ""
	var speed := float(beat.get("speed", Replays.SLOW))
	var slow := ("×%.1f 슬로우" % speed) if speed < 1.0 else ""
	tag.text = str(beat.get("tag", slow)) + ("  ·  %d/%d" % [_beat + 1, beats.size()] if beats.size() > 1 and not ["rewind", "pupil"].has(trope) else "")  # (a triple's beats counted; the rewind's two, and the pupil earthquake's, are one)
	caption.add_theme_font_size_override("font_size", 84 + 18 * _beat if beats.size() > 1 else 96)  # (louder each time, in a triple)
	line.add_theme_font_size_override("font_size", 40 if bool(beat.get("big_line", false)) else 24)
	if bool(beat.get("big_line", false)):
		line.position.y = FRAME_AT.y + Replays.SCREEN.y - 84
		line.size.y = 60
	var look := str(beat.get("look", ""))
	_look.set_shader_parameter("grey", 1.0 if look == "cctv" else 0.0)
	_look.set_shader_parameter("grain", 0.16 if look == "cctv" else 0.0)
	_look.set_shader_parameter("vhs", 1.0 if look == "vhs" else 0.0)
	_look.set_shader_parameter("quake", 1.0 if bool(beat.get("quake", false)) else 0.0)
	cctv.visible = look == "cctv"
	sparkle.visible = bool(beat.get("sparkle", false))
	box.get_parent().visible = beat.has("box")
	stamp.visible = false
	if caption.text != "":
		_slam(caption, -0.035)
	_show(0)


func _show(step: int) -> void:
	_frame = step
	var beat: Dictionary = beats[_beat]
	var frames: Array = beat["frames"]
	if frames.is_empty():
		return
	var k := clampi(step, 0, frames.size() - 1)
	if bool(beat.get("reverse", false)):
		k = frames.size() - 1 - k
	var image: Image = frames[k]
	var crop: Rect2i = beat["crop"]
	_shown_image = image.get_region(crop.intersection(Rect2i(Vector2i.ZERO, image.get_size())))
	picture.texture = ImageTexture.create_from_image(_shown_image)
	if beat.has("box"):
		var face: Image = frames[mini(k + int(beat["box"]["lag"]), frames.size() - 1)]
		var box_crop: Rect2i = beat["box"]["crop"]
		_box_image = face.get_region(box_crop.intersection(Rect2i(Vector2i.ZERO, face.get_size())))
		box.texture = ImageTexture.create_from_image(_box_image)
	played += 1
	bar_fill.size.x = (Replays.SCREEN.x - 120) * minf(float(played) / maxf(float(_total), 1.0), 1.0)


## A freeze: the last frame held, greyed, the stamp slammed on it.
func _freeze(beat: Dictionary) -> void:
	_held = true
	_look.set_shader_parameter("grey", 0.85)
	if str(beat.get("stamp", "")) != "":
		stamp.visible = true
		_slam(stamp, 0.12)
		if sting.is_valid():
			sting.call("screen_stamp")


## Slams onto the screen: from big and tilted, down to size (as the recap's title card).
func _slam(node: Control, tilt: float) -> void:
	if node.size.x > 0.0:
		node.pivot_offset = node.size / 2
	node.scale = Vector2(1.6, 1.6)
	node.rotation = tilt - 0.08
	var tween := create_tween()
	tween.tween_property(node, "scale", Vector2.ONE, 0.25 * time_scale).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "rotation", tilt, 0.25 * time_scale)
