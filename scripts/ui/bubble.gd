class_name Bubble
extends Control
## A speech bubble over whoever's speaking, with its tail pointing down at them, a header
## saying who they're talking to, and a curved line from the bubble to the listener. It
## follows them (someone still walking to their stool, the owner moving round), and shows a
## long line a page at a time (see Talk.bubble_pages); the transcript keeps the full record.
## A sworn word's bleeped on it (rules/censor.gd: a dark block, 삐— in pink, its hover the why).
## A line the PD can pin (pin_id, a line said: visit.gd's _said_line) pins from its bubble too
## (5 Dec, chasing pins: docs/mockups/pin-from-bubble.html): hovered, its 📌 pops into the corner
## and a red ring goes round it; a click pins it (on_pin), and a pinned one keeps its 📌 lit and
## its paper tinted. A hovered bubble holds still: it doesn't fade or go while the mouse is on it.

const NARROW := 330.0
const WIDE := 440.0  # for a long line, so it stays a few lines tall
const ABOVE_HEAD := 36.0  # the bubble sits this far above the top of the speaker's head (over their name)
const GIVE_WAY_GAP := 10.0  # between a dimmed bubble and a newer one it steps aside for
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const PAPER := Ktv.PAPER
const INK := Ktv.INK
const Censor = preload("res://scripts/rules/censor.gd")
const Text = preload("res://scripts/rules/text.gd")
const PIN_RED := Color("ff4f6d")  # (the camera's red, PdDesk.CAMERA_RED: a pinned line's in the transcript)
const PIN_TIP := "Pin this line for the episode: three a night, for \"Previously on…\" (a fourth drops the oldest; click again to unpin)"
const PINNED_TIP := "Pinned for the episode: click to let it go"

var speaker: Control  # whoever's speaking (stage coordinates)
var listener: Control  # whoever they're talking to (or null)
var colour := Color.WHITE  # the speaker's colour: the bubble's border and the line
var stage_width := 1872.0
var width := NARROW

var _panel: PanelContainer
var _header: Label
var _body: RichTextLabel
var _tail: Polygon2D
var _line: Line2D
var _listener_tag: Label
var pin_id := -1  # the line said it shows, if the PD can pin it (else -1: a welcome, a goodbye, the crew's night)
var on_pin: Callable  # (pin_id) -> void: clicked
var is_pinned: Callable  # (pin_id) -> bool
var hovered := false
var pinned := false
var going := false  # told to go (a newer line, or its time up): held while hovered, then gone
var give_way_to: Array = []  # newer bubbles still up: this one (dimmed) steps aside so they don't sit on it
var _fade_on_going := true
var _dimmed := false
var _style: StyleBoxFlat
var _ring: Panel
var _badge: PanelContainer
var _badge_style: StyleBoxFlat


func setup(header_text: String, header_colour: Color, wide: bool = false) -> void:
	width = WIDE if wide else NARROW
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line = Line2D.new()
	_line.width = 3.0
	_line.default_color = Color(colour, 0.85)
	_line.antialiased = true
	add_child(_line)
	_tail = Polygon2D.new()
	_tail.color = PAPER
	add_child(_tail)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	_style = style
	style.bg_color = PAPER
	style.border_color = colour
	style.set_border_width_all(3)
	style.set_corner_radius_all(14)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 8
	style.shadow_color = Color(0, 0, 0, 0.3)
	style.shadow_offset = Vector2(2, 3)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.custom_minimum_size = Vector2(width, 0)
	_ring = Panel.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color(PIN_RED, 0.6)
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(18)
	_ring.add_theme_stylebox_override("panel", ring)
	_ring.visible = false
	add_child(_ring)
	add_child(_panel)
	if pin_id >= 0:
		_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_panel.gui_input.connect(_on_panel_input)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	_panel.add_child(column)
	_header = Label.new()
	_header.name = "Header"
	_header.text = header_text
	_header.add_theme_font_size_override("font_size", 13)
	_header.add_theme_color_override("font_color", header_colour.darkened(0.35))
	column.add_child(_header)
	_body = RichTextLabel.new()
	_body.name = "Body"
	_body.bbcode_enabled = true
	_body.fit_content = true
	_body.scroll_active = false
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(width - 24, 0)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_theme_font_size_override("normal_font_size", 17)
	_body.add_theme_color_override("default_color", INK)
	column.add_child(_body)
	_badge = PanelContainer.new()
	_badge.name = "Pin"
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge_style = StyleBoxFlat.new()
	_badge_style.set_corner_radius_all(17)
	_badge_style.set_border_width_all(2)
	_badge_style.border_color = PIN_RED
	_badge_style.shadow_color = Color(0, 0, 0, 0.35)
	_badge_style.shadow_offset = Vector2(1, 2)
	_badge_style.content_margin_left = 6
	_badge_style.content_margin_right = 6
	_badge_style.content_margin_top = 3
	_badge_style.content_margin_bottom = 3
	_badge.add_theme_stylebox_override("panel", _badge_style)
	var pin_label := Label.new()
	pin_label.text = "📌"
	pin_label.add_theme_font_size_override("font_size", 16)
	_badge.add_child(pin_label)
	_badge.visible = false
	add_child(_badge)
	# The listener's name tag lights up while they're being spoken to.
	if listener != null:
		_listener_tag = listener.get_node_or_null("Tag") as Label
		if _listener_tag != null:
			_listener_tag.add_theme_color_override("font_color", Color("ffe9a8"))
	_place()


## One page of the line.
func show_page(text: String) -> void:
	_body.text = Censor.bleeped_bbcode(text)
	var bleeped := not Censor.sworn(text).is_empty()
	_body.mouse_filter = Control.MOUSE_FILTER_PASS if bleeped else Control.MOUSE_FILTER_IGNORE  # (its hover only when there's a bleep to explain)
	_body.tooltip_text = Text.tip(Censor.BLEEP_MEANS) if bleeped else ""


## The page on show, as it reads on air (삐— for a sworn word).
func shown_text() -> String:
	return _body.get_parsed_text()


## A newer line's been said: this one fades back and loses its line to the listener.
func dim() -> void:
	_dimmed = true
	if not hovered:
		modulate = Color(1, 1, 1, 0.45)
	_line.visible = false
	_let_go_of_listener()


## Time to go (fade: faded out, else straight away); held while it's hovered, then gone.
func go(fade: bool = true) -> void:
	going = true
	_fade_on_going = fade
	if not hovered:
		_leave()


func _leave() -> void:
	if is_queued_for_deletion():
		return
	if not _fade_on_going:
		queue_free()
		return
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.6)
	fade.tween_callback(queue_free)


func _process(_delta: float) -> void:
	if not is_instance_valid(speaker) or speaker.is_queued_for_deletion():
		queue_free()
		return
	_place()
	if pin_id >= 0 and _panel != null:
		_show_pin(_mouse_on_it(), is_pinned.is_valid() and bool(is_pinned.call(pin_id)))


## Whether the mouse is on this bubble (and not on another over it).
func _mouse_on_it() -> bool:
	var over := get_viewport().gui_get_hovered_control()
	return over != null and (over == _panel or _panel.is_ancestor_of(over))


## The 📌 and the ring as hovered and pinned say; a bubble let go of the mouse goes, if it was due to.
func _show_pin(now_hovered: bool, now_pinned: bool) -> void:
	if now_hovered == hovered and now_pinned == pinned:
		return
	var was_hovered := hovered
	hovered = now_hovered
	pinned = now_pinned
	_ring.visible = hovered
	_badge.visible = hovered or pinned
	_badge_style.bg_color = PIN_RED if pinned else Ktv.CREAM
	_style.bg_color = PAPER.lerp(PIN_RED, 0.12) if pinned else PAPER
	_tail.color = _style.bg_color
	_panel.tooltip_text = Text.tip(PINNED_TIP if pinned else PIN_TIP)
	if hovered and not was_hovered:
		_badge.pivot_offset = _badge.size / 2
		_badge.scale = Vector2(0.6, 0.6)
		create_tween().tween_property(_badge, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var tween := create_tween()
		tween.tween_property(self, "modulate:a", 1.0, 0.1)  # (a dimmed one brightened while it's hovered)
	elif was_hovered and not hovered:
		if going:
			_leave()
		elif _dimmed:
			modulate = Color(1, 1, 1, 0.45)


func _on_panel_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and on_pin.is_valid():
		_panel.accept_event()
		on_pin.call(pin_id)


func _exit_tree() -> void:
	_let_go_of_listener()


func _let_go_of_listener() -> void:
	if _listener_tag != null and is_instance_valid(_listener_tag):
		_listener_tag.remove_theme_color_override("font_color")
	_listener_tag = null


## Where this bubble's panel can go, from x (its place over the speaker) at top: there, unless a
## newer bubble's on it (give_way_to), then the nearest place beside one that's clear of them all,
## on the stage (6 Dec's stills: neighbours' bubbles stacked on each other). None clear: x.
func clear_x(x: float, top: float, height: float) -> float:
	var others: Array = []
	for newer in give_way_to:
		if is_instance_valid(newer) and not newer.is_queued_for_deletion() and newer._panel != null:
			others.append(Rect2(newer._panel.position, newer._panel.size))
	var tries: Array = [x]
	for rect in others:
		tries.append(clampf(rect.position.x - width - GIVE_WAY_GAP, 6.0, stage_width - width - 6.0))
		tries.append(clampf(rect.end.x + GIVE_WAY_GAP, 6.0, stage_width - width - 6.0))
	tries.sort_custom(func(one: float, other: float) -> bool: return absf(one - x) < absf(other - x))
	for t in tries:
		var mine := Rect2(t, top, width, height)
		if not others.any(func(rect: Rect2) -> bool: return rect.intersects(mine)):
			return t
	return x


## Over the speaker's head (kept on the stage; aside if a newer bubble's there: clear_x), the
## tail down to them, and the line curving from the bubble's edge nearest the listener down to
## the listener's head.
func _place() -> void:
	var head := speaker.position + Vector2(40, 0)
	var bottom := head.y - ABOVE_HEAD
	var height := _panel.size.y
	var top := maxf(4.0, bottom - height)
	var x := clear_x(clampf(head.x - width / 2, 6.0, stage_width - width - 6.0), top, height)
	_panel.position = Vector2(x, top)
	var base_x := clampf(head.x, x + 18.0, x + width - 18.0)
	var panel_bottom := _panel.position.y + height
	_ring.position = _panel.position - Vector2(6, 6)
	_ring.size = _panel.size + Vector2(12, 12)
	_badge.position = _panel.position + Vector2(_panel.size.x - _badge.size.x / 2 - 4, -_badge.size.y / 2 + 2)
	_tail.polygon = PackedVector2Array([Vector2(base_x - 10, panel_bottom - 3), Vector2(base_x + 10, panel_bottom - 3),
		Vector2(head.x, head.y - 8)])
	if listener == null or not is_instance_valid(listener) or not _line.visible:
		_line.clear_points()
		return
	var target := listener.position + Vector2(40, -6)
	var start := Vector2(clampf(target.x, x + 24.0, x + width - 24.0), panel_bottom - 2)
	var control := Vector2((start.x + target.x) / 2, minf(start.y, target.y) - 30.0)
	var points := PackedVector2Array()
	for k in 17:
		var t := k / 16.0
		points.append(start.lerp(control, t).lerp(control.lerp(target, t), t))
	_line.points = points
