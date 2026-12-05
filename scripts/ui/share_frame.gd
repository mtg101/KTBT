extends Control
## A shared still, laid out to be saved (Stage 5 of the instant replays: docs/mockups/share.html,
## 1 and 2): the moment's picture as it aired (whole art pixels, its look), its title card, the
## caption slammed in and the line under it, branded: the bug top left (KTBT, the channel under it,
## as the loading screen's), the show top right, the game's full name small bottom right. Wide
## (16:9, the picture filling it) or tall (9:16: a square of it, close on whoever it's about, the
## title card above and the words under). Drawn in a SubViewport by bar/share.gd and saved.

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Share = preload("res://scripts/rules/share.gd")

const PINK := Color("ff7eb6")

var tall := false
var picture: TextureRect
var k := 1.0  # the layout's scale: the tall one's drawn for 1920 tall, shown 1080 (Share.TALL_SCALE)


## parts: {"picture": Image (the moment's art pixels), "material" (its look, or null), "title",
## "caption", "line", "show", "at", "channel" ("on 달빛TV", or ""), "stamp" (a freeze's, or ""),
## "box": Image (the reaction box's face, or null), "box_name", "overlay": true for the words alone
## on nothing (a video's beat: ffmpeg lays them over the moving picture)}. is_tall: 9:16.
func setup(parts: Dictionary, is_tall: bool) -> void:
	tall = is_tall
	k = Share.TALL_SCALE if tall else 1.0
	name = "ShareFrame"
	clip_contents = true  # (a covering picture's odd pixel over the edge)
	var room := Vector2(Share.TALL if tall else Share.WIDE)
	size = room
	var overlay := bool(parts.get("overlay", false))
	if overlay:
		set_meta("transparent", true)  # (drawn on nothing: bar/share.gd's drawing reads it)
	else:
		var back := ColorRect.new()
		back.color = Ktv.BACKGROUND
		back.size = room
		add_child(back)
	var image: Image = null if overlay else parts.get("picture")
	if image != null and not image.is_empty():
		var times := 1
		if tall:  # (a square of it, close on its middle)
			image = image.get_region(Share.square(image.get_size()))
			times = Share.times(image.get_size(), Vector2i(Share.TALL.x, Share.TALL.x))
		else:  # (covering the frame, whole pixels)
			var fit := Share.cover(image.get_size(), Vector2i(room))
			image = image.get_region(fit["rect"])
			times = int(fit["times"])
		picture = TextureRect.new()
		picture.name = "SharePicture"
		picture.texture = ImageTexture.create_from_image(image)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_SCALE
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # (whole art pixels, crisp)
		picture.size = Vector2(image.get_size() * times)
		picture.position = Vector2((room.x - picture.size.x) / 2.0, float(Share.PICTURE_TOP) if tall else (room.y - picture.size.y) / 2.0)
		if parts.get("material") is Material:
			picture.material = parts["material"]
		add_child(picture)
	if not tall:
		_box(parts)
		_stamp(str(parts.get("stamp", "")))
	_bug(str(parts.get("channel", "")))
	_show(str(parts.get("show", "")), str(parts.get("at", "")))
	_title(str(parts.get("title", "")))
	_words(str(parts.get("caption", "")), str(parts.get("line", "")))
	var small := Ktv.label(Share.SMALL_NAME, _f(20 if tall else 22), Ktv.CREAM, _f(4), Ktv.INK)
	small.name = "ShareName"
	small.modulate.a = 0.85
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	small.size = Vector2(600, 30) * k
	small.position = room - Vector2(600 + 32, 30 + 24) * k
	add_child(small)


## KTBT top left, the channel under it (the loading screen's bug, bigger).
func _bug(channel: String) -> void:
	var bug := VBoxContainer.new()
	bug.name = "ShareBug"
	bug.add_theme_constant_override("separation", _f(-4))
	bug.position = Vector2(40, 30) * k
	var mark := Ktv.label(Share.GAME, _f(60 if tall else 68), Ktv.YELLOW, _f(14), Ktv.INK)
	mark.name = "ShareMark"
	bug.add_child(mark)
	if channel != "":
		var under := Ktv.label(channel, _f(26 if tall else 30), Ktv.CREAM, _f(10), Ktv.INK)
		under.name = "ShareChannel"
		bug.add_child(under)
	add_child(bug)


## The show, top right (wide) or under the bug (tall): its name and episode, the time under it.
func _show(show_words: String, at: String) -> void:
	if show_words == "":
		return
	var panel := PanelContainer.new()
	panel.name = "ShareShow"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Ktv.INK, 0.85)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(_f(12))
	panel.add_theme_stylebox_override("panel", style)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 0)
	var words := Ktv.label(show_words, _f(24 if tall else 26), Ktv.CREAM)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lines.add_child(words)
	if at != "" and not tall:
		var time := Ktv.label(at.to_upper(), 22, Ktv.MUTED)
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lines.add_child(time)
	panel.add_child(lines)
	add_child(panel)
	if tall:
		panel.position = Vector2(40, 170) * k
	else:  # (top right, growing leftwards: its size isn't known till it's drawn)
		panel.anchor_left = 1.0
		panel.anchor_right = 1.0
		panel.offset_left = -40.0
		panel.offset_right = -40.0
		panel.offset_top = 32.0
		panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN


## The title card, slammed in: bottom left (wide), above the picture (tall).
func _title(text: String) -> void:
	if text == "":
		return
	var card := PanelContainer.new()
	card.name = "ShareTitle"
	card.add_theme_stylebox_override("panel", Ktv.pill(Ktv.YELLOW, _f(8), _f(4), _f(22)))
	card.add_child(Ktv.label(text, _f(44 if tall else 52), Ktv.INK))
	card.rotation = -0.05
	add_child(card)
	if tall:
		card.position = Vector2(48, 250) * k
	else:  # (bottom left, growing upwards)
		card.anchor_top = 1.0
		card.anchor_bottom = 1.0
		card.offset_left = 56.0
		card.offset_top = -64.0
		card.offset_bottom = -64.0
		card.grow_vertical = Control.GROW_DIRECTION_BEGIN


## The caption, big, and the line under it: over the picture's foot (wide), under it (tall).
func _words(caption: String, line: String) -> void:
	if caption != "":
		var big := Ktv.label(caption, _f(140 if tall else 150), Color.WHITE, _f(30), Ktv.INK)
		big.name = "ShareCaption"
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		big.size = Vector2(size.x, 180 * k)
		big.position = Vector2(0, 1430 * k) if tall else Vector2(0, size.y - 330)
		big.pivot_offset = big.size / 2
		big.rotation = -0.035
		add_child(big)
	if line != "":
		var under := Ktv.label(line, _f(38 if tall else 40), Ktv.CREAM, _f(10), Ktv.INK)
		under.name = "ShareLine"
		under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		under.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if tall:
			under.size = Vector2(size.x - 120 * k, 120 * k)
			under.position = Vector2(60, 1640) * k
		else:  # (between the title card and the name, its foot 50 up: a second row grows upwards)
			under.custom_minimum_size = Vector2(size.x - 1200, 0)
			under.anchor_top = 1.0
			under.anchor_bottom = 1.0
			under.offset_left = 600.0
			under.offset_right = size.x - 600.0
			under.offset_top = -50.0
			under.offset_bottom = -50.0
			under.grow_vertical = Control.GROW_DIRECTION_BEGIN
		add_child(under)


## The reaction box: the listener's face, close, with their name (wide only).
func _box(parts: Dictionary) -> void:
	var face: Image = parts.get("box")
	if face == null or face.is_empty():
		return
	var at := Vector2(size.x - 560, 170)
	var edge := ColorRect.new()
	edge.name = "ShareBox"
	edge.color = PINK
	edge.position = at - Vector2(6, 6)
	edge.size = Vector2(492, 282)
	add_child(edge)
	var box := TextureRect.new()
	box.texture = ImageTexture.create_from_image(face)
	box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box.stretch_mode = TextureRect.STRETCH_SCALE
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.position = at
	box.size = Vector2(480, 270)
	add_child(box)
	var whose := str(parts.get("box_name", ""))
	if whose != "":
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", Ktv.pill(PINK, 6, 2, 12))
		pill.add_child(Ktv.label(whose.to_upper(), 24, Ktv.INK))
		pill.position = at + Vector2(260, 250)
		add_child(pill)


## A freeze's stamp (정지), slammed on (wide only).
func _stamp(text: String) -> void:
	if text == "":
		return
	var stamp := PanelContainer.new()
	stamp.name = "ShareStamp"
	var edge := StyleBoxFlat.new()
	edge.bg_color = Color(PINK, 0.18)
	edge.border_color = PINK
	edge.set_border_width_all(8)
	edge.set_corner_radius_all(8)
	edge.set_content_margin_all(18)
	stamp.add_theme_stylebox_override("panel", edge)
	stamp.add_child(Ktv.label(text, 110, PINK, 10, Ktv.INK))
	stamp.position = Vector2(size.x - 560, 190)
	stamp.rotation = 0.12
	add_child(stamp)


## The end card (docs/mockups/share.html, 3): a video's last second and a half: the game's name
## big, what it is, where to get it.
func setup_end(is_tall: bool) -> void:
	tall = is_tall
	k = Share.TALL_SCALE if tall else 1.0
	name = "ShareEndCard"
	var room := Vector2(Share.TALL if tall else Share.WIDE)
	size = room
	var back := ColorRect.new()
	back.color = Ktv.BACKGROUND
	back.size = room
	add_child(back)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", _f(14))
	column.size = room
	add_child(column)
	var mark := Ktv.label(Share.GAME, _f(240 if not tall else 220), Ktv.YELLOW, _f(24), Ktv.INK)
	mark.name = "EndMark"
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mark.add_theme_color_override("font_shadow_color", PINK)
	mark.add_theme_constant_override("shadow_offset_y", _f(14))
	mark.add_theme_constant_override("shadow_offset_x", 0)
	column.add_child(mark)
	for line in [[Share.GAME_NAME, 64, Ktv.CREAM], [Share.TAGLINE, 40, Ktv.MUTED]]:
		var words := Ktv.label(str(line[0]), _f(int(line[1])), line[2])
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size = Vector2(room.x - 120 * k, 0)
		column.add_child(words)
	var where := PanelContainer.new()
	where.name = "EndWhere"
	var edge := StyleBoxFlat.new()
	edge.bg_color = Color(PINK, 0.12)
	edge.border_color = PINK
	edge.set_border_width_all(_f(4))
	edge.set_corner_radius_all(_f(6))
	edge.set_content_margin_all(_f(16))
	where.add_theme_stylebox_override("panel", edge)
	where.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	where.add_child(Ktv.label(Share.WHERE.to_upper(), _f(40), PINK))
	column.add_child(where)


## A size (a font's, a margin's) at the layout's scale.
func _f(value: int) -> int:
	return roundi(value * k)
