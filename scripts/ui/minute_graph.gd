extends Control
## The minute-by-minute ratings' line in the top bar, beside the 시청률 (bar/minute_line.gd's samples): the
## night from opening to closing across, the line so far in mint, the level it settles to faint under
## it, and the peak minute marked in the camera's red. Its hover is a card (ui/hover_card.gd: the
## line again, big, and its figures), set by the tent (visit.gd _show_minutes). Across, tonight's
## hours (show_line's), not always 6pm to 3am.

signal shown  # (each time its card opens: counted in the night's stats)

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const HoverCard = preload("res://scripts/ui/hover_card.gd")

const PEAK_RED := Color("ff4f6d")  # (the camera's REC)
const HEADROOM := 1.2  # the top of the graph, over the line's highest so far
const LOWEST_TOP := 3.0  # ...never lower than this, so a quiet start isn't a wild line

var samples: Array = []  # MinuteRatings.sample (shared with the minute line: not copied)
var top: Dictionary = {}  # the peak so far
var open := float(NightRules.OPEN_MINUTES)  # tonight's hours, across
var close := float(NightRules.CLOSE_MINUTES)
var card := {}  # its hover card (HoverCard's format; {}: the plain tooltip). On the card's own big line, {}.


func _init() -> void:
	custom_minimum_size = Vector2(0, 40)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP  # (for its hover)


func _make_custom_tooltip(_for_text: String) -> Object:
	if card.is_empty():
		return null
	shown.emit()
	return HoverCard.build(card)


## hours: tonight's ({"open", "close"}: NightRules), across; {} keeps what it had.
func show_line(line_samples: Array, peak: Dictionary, hours: Dictionary = {}) -> void:
	samples = line_samples
	top = peak
	if not hours.is_empty():
		open = float(hours["open"])
		close = float(hours["close"])
	queue_redraw()


## Where a minute and a level go in the graph.
func _point(at: float, value: float, ceiling: float) -> Vector2:
	var span := maxf(close - open, 60.0)
	var x := (at - open) / span * size.x
	return Vector2(x, size.y - 2.0 - clampf(value / ceiling, 0.0, 1.0) * (size.y - 4.0))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Ktv.BACKGROUND)
	for hour in range(ceili(open / 60.0) + (1 if is_equal_approx(fmod(open, 60.0), 0.0) else 0), ceili(close / 60.0)):  # (a faint tick each hour)
		var x := _point(hour * 60.0, 0.0, 1.0).x
		draw_line(Vector2(x, size.y - 4.0), Vector2(x, size.y), Ktv.MUTED.darkened(0.4), 1.0)
	if samples.size() < 2:
		return
	var highest := LOWEST_TOP
	for one in samples:
		highest = maxf(highest, float(one["level"]))
	var ceiling := highest * HEADROOM
	var level_points := PackedVector2Array()
	var line_points := PackedVector2Array()
	for one in samples:
		level_points.append(_point(float(one["at"]), float(one["base"]), ceiling))
		line_points.append(_point(float(one["at"]), float(one["level"]), ceiling))
	draw_polyline(level_points, Ktv.MINT.darkened(0.55), 1.0)
	draw_polyline(line_points, Ktv.MINT, 2.0)
	if not top.is_empty():
		draw_circle(_point(float(top["at"]), float(top["level"]), ceiling), 3.5, PEAK_RED)
