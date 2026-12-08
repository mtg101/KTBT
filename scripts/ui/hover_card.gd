extends Label
## A label whose hover is a card, not a block of text (29 Nov: the top bar's hovers had grown
## too big for the plain tooltip): a heading in a stripe of its colour, the line under it,
## labelled rows, and if it has them a bar (how far along something is), a graph (the minute
## line, big) and a note. One-liners and Hangul keep the plain tooltip; anything with three or
## more facts gets a card. The rules files say what's on one, as data (Text.card_text has the
## format); build() draws it, for anything else that wants a card for its hover too (the
## minute line, ui/minute_graph.gd). Its tooltip_text is the same card in plain words, so a
## hover still opens (Godot asks for one) and the tests and the crew can read it.
## Hangul on a card needs its English beside it: a hover can't have a hover of its own.

signal shown  # (each time its card opens: counted in the night's stats)

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Text = preload("res://scripts/rules/text.gd")

const WIDTH := 400.0  # the card's width (its rows wrap inside it)
const LABEL_WIDTH := 92.0  # ...the rows' labels' column
const GRAPH_SIZE := Vector2(WIDTH, 96)  # the big minute line, on its card
const STRIPES := {"orange": Ktv.ORANGE, "mint": Ktv.MINT, "pink": Ktv.PINK, "yellow": Ktv.YELLOW}
## The card's own ground, solid (29 Nov: the tooltip's see-through panel was hard to read over
## the tent): given to the tooltip's panel as the card goes into it, its edge in the stripe's colour.
const GROUND := Color(0.10, 0.09, 0.19)  # (the panels' navy, darker, and not see-through)

var card := {}  # what's on it (Text.card_text's format; a "graph" too: {"samples", "peak"})


## Put a card on it: its tooltip_text as the card in plain words (set only when it's changed:
## the top bar's are worked out every frame).
func set_card(new_card: Dictionary) -> void:
	card = new_card
	var words := Text.tip(Text.card_text(card))
	if words != tooltip_text:
		tooltip_text = words


func _make_custom_tooltip(_for_text: String) -> Object:
	if card.is_empty():
		return null  # (the plain tooltip)
	shown.emit()
	return build(card)


## The card, drawn: inside the tooltip's own panel, so it looks like the game's other hovers.
static func build(data: Dictionary) -> Control:
	var stripe: Color = STRIPES.get(str(data.get("stripe", "")), Ktv.MUTED)
	var box := VBoxContainer.new()
	box.name = "HoverCard"
	box.custom_minimum_size = Vector2(WIDTH, 0)
	box.add_theme_constant_override("separation", 6)
	box.tree_entered.connect(func(): solid_ground(box, stripe))  # (the tooltip's panel, made solid)
	var top := PanelContainer.new()  # the heading, in its stripe
	top.name = "HoverCardTop"
	var top_style := StyleBoxFlat.new()
	top_style.bg_color = Ktv.PANEL.lightened(0.06)
	top_style.border_color = stripe
	top_style.border_width_left = 4
	top_style.content_margin_left = 10
	top_style.content_margin_right = 8
	top_style.content_margin_top = 5
	top_style.content_margin_bottom = 5
	top.add_theme_stylebox_override("panel", top_style)
	box.add_child(top)
	var heading := VBoxContainer.new()
	heading.add_theme_constant_override("separation", 1)
	top.add_child(heading)
	heading.add_child(_words("HoverCardTitle", str(data.get("title", "")), 17, Ktv.CREAM))
	if str(data.get("subtitle", "")) != "":
		heading.add_child(_words("HoverCardSubtitle", str(data["subtitle"]), 14, Ktv.MUTED))
	var graph: Dictionary = data.get("graph", {})
	if not graph.is_empty():
		var line: Control = load("res://scripts/ui/minute_graph.gd").new()  # (loaded, not preloaded: the graph's own hover is a card)
		line.name = "HoverCardGraph"
		line.custom_minimum_size = GRAPH_SIZE
		line.call("show_line", graph.get("samples", []), graph.get("peak", {}), graph.get("hours", {}))
		box.add_child(line)
	var rows: Array = data.get("rows", [])
	if not rows.is_empty():
		var grid := GridContainer.new()
		grid.name = "HoverCardRows"
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 4)
		for row in rows:
			var named := _words("", str(row[0]), 14, Ktv.MUTED)
			named.custom_minimum_size = Vector2(LABEL_WIDTH, 0)
			named.autowrap_mode = TextServer.AUTOWRAP_OFF
			grid.add_child(named)
			var value := _words("", str(row[1]), 15, Ktv.LIGHT)
			value.custom_minimum_size = Vector2(WIDTH - LABEL_WIDTH - 10, 0)
			grid.add_child(value)
		box.add_child(grid)
	var bar: Dictionary = data.get("bar", {})
	if not bar.is_empty():
		var meter := ProgressBar.new()
		meter.name = "HoverCardBar"
		meter.show_percentage = false
		meter.custom_minimum_size = Vector2(WIDTH, 10)
		meter.max_value = 1.0
		meter.step = 0.0
		meter.value = clampf(float(bar.get("fraction", 0.0)), 0.0, 1.0)
		var fill := StyleBoxFlat.new()
		fill.bg_color = stripe
		fill.set_corner_radius_all(3)
		meter.add_theme_stylebox_override("fill", fill)
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0, 0, 0, 0.45)
		track.set_corner_radius_all(3)
		meter.add_theme_stylebox_override("background", track)
		box.add_child(_words("HoverCardBarLabel", "%s: %s" % [bar.get("label", ""), bar.get("text", "")], 14, Ktv.LIGHT))
		box.add_child(meter)
	if str(data.get("note", "")) != "":
		box.add_child(_words("HoverCardNote", str(data["note"]), 13, Ktv.MUTED))
	return box


## Put a card on any control (a Button, a CheckBox, a LinkButton...): kept as its "hover_card"
## meta, which ui/hovers.gd draws; its tooltip_text the same card in plain words (the tests and
## the crew read it, and it's what makes the control hovered at all).
static func attach(control: Control, data: Dictionary) -> void:
	control.set_meta("hover_card", data)
	control.tooltip_text = Text.tip(Text.card_text(data))


## A card from a plain hover's words, so no hover is ever a block of text (8 Dec): the control's
## own words as its heading (a button's label, a Hangul word, a tick box's name) and the hover's
## words under it; with none, or as long as the hover, the hover's first sentence as the heading
## and the rest under it.
static func from_words(heading: String, words: String) -> Dictionary:
	var said := Text.unwrap(words.strip_edges())  # (Text.tip's wrapping undone: the card wraps its words)
	var title := heading.strip_edges()
	if title.length() > HEADING_MOST or title.contains("\n") or title == said:
		title = ""
	var note := said
	if title == "":
		var cut := _first_break(said)
		title = said if cut < 0 else said.substr(0, cut)
		note = "" if cut < 0 else said.substr(cut + 1).strip_edges()
		title = title.strip_edges().trim_suffix(".").trim_suffix(":")
	return {"title": title.replace("\n", " "), "note": note, "stripe": "orange"}


const HEADING_MOST := 40  # (a control's words longer than this aren't a heading: a bubble's line)


## Where a hover's first sentence ends (". ", ": ", "? ", "! " or a new line), or -1.
static func _first_break(said: String) -> int:
	var best := -1
	for mark in [". ", ": ", "? ", "! ", "\n"]:
		var at := said.find(mark)
		if at >= 0 and (best < 0 or at < best):
			best = at
	return best


## The tooltip's panel round a card, solid: Godot puts the card in a popup panel of its own
## (a Window) whose look is the theme's see-through TooltipPanel; this one gets its own.
static func solid_ground(drawn: Control, edge: Color) -> void:
	var holder := drawn.get_parent()
	if not holder is Window:
		return
	(holder as Window).add_theme_stylebox_override("panel", ground_style(edge))


## The card's solid ground and its edge.
static func ground_style(edge: Color) -> StyleBoxFlat:
	var ground := StyleBoxFlat.new()
	ground.bg_color = GROUND
	ground.border_color = edge.darkened(0.35)
	ground.set_border_width_all(2)
	ground.set_corner_radius_all(6)
	ground.set_content_margin_all(10)
	ground.shadow_color = Color(0, 0, 0, 0.5)
	ground.shadow_size = 6
	return ground


static func _words(called: String, said: String, font_size: int, colour: Color) -> Label:
	var words := Label.new()
	if called != "":
		words.name = called
	words.text = said
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(WIDTH - 20, 0)
	words.add_theme_font_size_override("font_size", font_size)
	words.add_theme_color_override("font_color", colour)
	return words
