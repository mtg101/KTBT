extends Control
## The NG outtakes on TV (NG 모음: docs/mockups/replay-tropes.html, 7): at 3am after the end card,
## letterboxed over the summary, NG 모음 ▸ OUTTAKES slammed in, then tonight's turned-down lines one
## at a time (rules/outtakes.gd): whose and when, the line, "NG" stamped on it, why it was cut.
## Plays itself; Skip ▸ (or a click anywhere) ends it. bar/outtakes.gd decides what's on it.

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")
const Glossary = preload("res://scripts/rules/glossary.gd")
const Outtakes = preload("res://scripts/rules/outtakes.gd")

signal finished(skipped: bool)

const SIZE := Vector2(1920, 1080)
const BARS := 90.0
const CARD_AT := Vector2(460, 330)
const CARD_SIZE := Vector2(1000, 300)
const PINK := Color("ff7eb6")

var time_scale := 1.0  # (tests: < 1 plays it quicker)
var sting := Callable()  # (sound): a sound as each NG's stamped
var takes: Array = []  # Outtakes.pick's: {"who", "line", "why", "at"}, the who as shown, the at as the clock says it
var title: PanelContainer
var heading: Label  # whose and when
var line: Label
var why: Label
var stamp: PanelContainer
var skip: Button
var shown := -1  # the outtake on screen (0 on)
var skipped := false
var _elapsed := 0.0
var _done := false


## Builds it: the outtakes, each {"who" (as shown), "line", "why", "when" (the clock in words)}.
func setup(outtakes: Array) -> void:
	takes = outtakes
	name = "NgScreen"
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP  # (a click anywhere skips it)
	z_index = 50
	var dim := ColorRect.new()
	dim.size = SIZE
	dim.color = Color(Ktv.BACKGROUND, 0.9)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	for bar_y in [0.0, SIZE.y - BARS]:
		var bar := ColorRect.new()
		bar.position = Vector2(0, bar_y)
		bar.size = Vector2(SIZE.x, BARS)
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
	var over := Ktv.label("AFTER THE END CARD", 20, Ktv.MUTED, 4, Ktv.INK)
	over.position = Vector2(CARD_AT.x, CARD_AT.y - 60)
	over.size = Vector2(CARD_SIZE.x, 30)
	over.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(over)
	var card := Panel.new()
	var edge := StyleBoxFlat.new()
	edge.bg_color = Ktv.PANEL
	edge.border_color = Color("4a4770")
	edge.set_border_width_all(3)
	edge.set_corner_radius_all(8)
	card.add_theme_stylebox_override("panel", edge)
	card.position = CARD_AT
	card.size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	heading = Ktv.label("", 22, Ktv.YELLOW, 4, Ktv.INK)
	heading.name = "NgWho"
	heading.position = CARD_AT + Vector2(40, 30)
	heading.size = Vector2(CARD_SIZE.x - 80, 32)
	add_child(heading)
	line = Ktv.label("", 34, Ktv.CREAM, 6, Ktv.INK)
	line.name = "NgLine"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.position = CARD_AT + Vector2(40, 80)
	line.size = Vector2(CARD_SIZE.x - 80, 150)
	add_child(line)
	why = Ktv.label("", 22, Color("7ec8ff"), 4, Ktv.INK)
	why.name = "NgWhy"
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	why.position = Vector2(CARD_AT.x, CARD_AT.y + CARD_SIZE.y + 24)
	why.size = Vector2(CARD_SIZE.x, 32)
	add_child(why)
	stamp = PanelContainer.new()
	stamp.name = "NgStamp"
	var stamp_edge := StyleBoxFlat.new()
	stamp_edge.bg_color = Color(PINK, 0.18)
	stamp_edge.border_color = PINK
	stamp_edge.set_border_width_all(6)
	stamp_edge.set_corner_radius_all(6)
	stamp_edge.set_content_margin_all(12)
	stamp.add_theme_stylebox_override("panel", stamp_edge)
	stamp.add_child(Ktv.label(Outtakes.STAMP, 72, PINK, 8, Ktv.INK))
	stamp.position = CARD_AT + Vector2(CARD_SIZE.x - 150, -40)
	stamp.rotation = 0.2
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stamp)
	title = PanelContainer.new()
	title.name = "NgTitle"
	title.add_theme_stylebox_override("panel", Ktv.pill(Ktv.YELLOW, 8, 4, 22))
	title.position = Vector2(CARD_AT.x - 60, 150)
	title.rotation = -0.07
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.tooltip_text = Text.tip(Outtakes.MEANS)
	title.add_child(Ktv.label(Outtakes.TITLE, 44, Ktv.INK))
	add_child(title)
	skip = Button.new()
	skip.name = "NgSkip"
	skip.text = "Skip ▸"
	skip.focus_mode = Control.FOCUS_NONE
	skip.custom_minimum_size = Vector2(100, 40)
	skip.position = Vector2(CARD_AT.x + CARD_SIZE.x - 100, CARD_AT.y + CARD_SIZE.y + 90)
	skip.pressed.connect(end.bind(true))
	add_child(skip)
	_slam(title, -0.07)
	_next()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		end(true)


func _process(delta: float) -> void:
	if _done or takes.is_empty():
		return
	_elapsed += delta / maxf(time_scale, 0.0001)
	if _elapsed >= Outtakes.CARD_SECONDS:
		if shown + 1 >= takes.size():
			end(false)
			return
		_next()


## Done (the end, or Skip): says so and frees itself.
func end(was_skipped: bool) -> void:
	if _done:
		return
	_done = true
	skipped = was_skipped
	finished.emit(was_skipped)
	queue_free()


func _next() -> void:
	shown += 1
	_elapsed = 0.0
	if takes.is_empty():
		return
	var take: Dictionary = takes[shown]
	heading.text = "%s · %s" % [str(take["who"]).to_upper(), str(take.get("when", "")).to_upper()]
	line.text = "«%s»" % str(take["line"])
	line.tooltip_text = Text.tip(Glossary.hangul_tips(line.text)) if Glossary.hangul_tips(line.text) != "" else ""
	why.text = "cut: %s" % str(take["why"])
	_slam(stamp, 0.2)
	if sting.is_valid():
		sting.call("screen_stamp")


## Slams onto the screen: from big and tilted, down to size.
func _slam(node: Control, tilt: float) -> void:
	if node.size.x > 0.0:
		node.pivot_offset = node.size / 2
	node.scale = Vector2(1.6, 1.6)
	node.rotation = tilt - 0.08
	var tween := create_tween()
	tween.tween_property(node, "scale", Vector2.ONE, 0.25 * time_scale).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(node, "rotation", tilt, 0.25 * time_scale)
