extends Node
## Every hover in the game, drawn as a card (8 Dec, the user: "make sure all our hovers are the new
## style"): Godot's own plain tooltip is never shown (project.godot's tooltip delay is an hour),
## and this, Game's child, shows one instead. Whatever's under the mouse (in the window, an open
## dialog or a drop-down list), after HOVER_DELAY: its own card if it makes one (HoverCard,
## HoverButton, the portraits, the minute line: _make_custom_tooltip), the card put on it
## (HoverCard.attach), or else a card from its words (HoverCard.from_words: its own words as the
## heading, the hover's under them). Its tooltip_text stays what the tests and the crew read.

const HoverCard = preload("res://scripts/ui/hover_card.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")

const HOVER_DELAY := 0.5  # (as Godot's own was)
const OFFSET := Vector2(14, 22)  # below and right of the mouse, as Godot's own, so it's never under it

var _key := ""  # what's hovered: its id and its words
var _waited := 0.0
var _held := false  # a click hides it till the mouse is on something else
var _panel: PopupPanel = null
var _shown_text := ""  # the words on the card that's up, and where the mouse was then
var _shown_mouse := Vector2.ZERO


func _process(delta: float) -> void:
	var found := _hovered()
	# (Keyed by what's hovered, not its words: a card whose words change as it's open, as the top
	# bar's clock, stays up, as Godot's own did; it's redrawn when the mouse moves on it.)
	var key := key_of(found)
	if key != _key:
		hide_card()
		_key = key
		_waited = 0.0
		_held = false
	if key == "" or _held:
		return
	if _panel != null:
		var mouse := get_tree().root.get_mouse_position()
		if str(found["text"]) != _shown_text and mouse != _shown_mouse:
			hide_card()
			show_card(found)
		return
	_waited += delta
	if _waited >= HOVER_DELAY:
		show_card(found)


## What a hover's kept by: the control (or a list's item), not its words (8 Dec: the top bar's
## clock changing its card's words every game minute made it flash on and off).
static func key_of(found: Dictionary) -> String:
	return "" if found.is_empty() else "%d|%d" % [found["owner"].get_instance_id(), int(found.get("item", -1))]


func _input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed):
		hide_card()
		_held = true


## What's under the mouse with a hover: {"owner", "text", "window", "control" (or null: a list's
## item), "heading"}; {} for nothing. Open dialogs and lists first (they're on top), then the window.
func _hovered() -> Dictionary:
	var root := get_tree().root
	if root == null:
		return {}
	var windows: Array = root.get_embedded_subwindows()
	for k in range(windows.size() - 1, -1, -1):
		var window := windows[k] as Window
		if window == null or not window.visible or window == _panel:
			continue
		if not Rect2(window.position, window.size).has_point(root.get_mouse_position()):
			continue
		if window is PopupMenu:
			var list := window as PopupMenu
			var item := list.get_focused_item()
			if item < 0 or list.get_item_tooltip(item) == "":
				return {}
			return {"owner": list, "item": item, "text": list.get_item_tooltip(item), "tip": list.get_item_tooltip(item), "window": list, "control": null, "heading": list.get_item_text(item)}
		return _in(window)
	return _in(root)


## The hovered control in this window and its hover (up through parents that let the mouse
## through, as Godot's own does).
static func _in(window: Viewport) -> Dictionary:
	return hover_of(window.gui_get_hovered_control(), window)


## A control's hover, or its parents' up through those that let the mouse through.
static func hover_of(from: Control, window: Viewport) -> Dictionary:
	var control := from
	while control != null:
		var text := control.get_tooltip(control.get_local_mouse_position())
		if text != "":
			return {"owner": control, "text": text, "tip": text, "window": window, "control": control, "heading": heading_of(control)}
		if control.mouse_filter != Control.MOUSE_FILTER_PASS:
			return {}
		control = control.get_parent() as Control
	return {}


## A control's own words, for its card's heading ("" if it has none).
static func heading_of(control: Control) -> String:
	if control is Button:
		return (control as Button).text
	if control is Label:
		return (control as Label).text
	return ""


## The card for a hover: the control's own (its _make_custom_tooltip, or the one put on it), or one
## from its words.
static func card_for(control: Control, tip: String, heading: String) -> Control:
	if control != null and control.has_meta("hover_card"):
		return HoverCard.build(control.get_meta("hover_card"))
	if control != null and control.has_method("_make_custom_tooltip"):
		var made = control.call("_make_custom_tooltip", tip)
		if made is Control:
			return made
	return HoverCard.build(HoverCard.from_words(heading, tip))


## The card, shown by the mouse in the hovered window (kept till the hover changes or a click).
func show_card(found: Dictionary) -> void:
	var window: Viewport = found["window"]
	_shown_text = str(found["text"])
	_shown_mouse = get_tree().root.get_mouse_position() if is_inside_tree() else Vector2.ZERO
	var drawn := card_for(found["control"], str(found["tip"]), str(found["heading"]))
	_panel = PopupPanel.new()
	_panel.name = "HoverPanel"
	_panel.transient = true
	_panel.unfocusable = true
	_panel.mouse_passthrough = true
	_panel.add_theme_stylebox_override("panel", HoverCard.ground_style(Ktv.ORANGE))
	_panel.add_child(drawn)
	window.add_child(_panel)  # (in the hovered window, so it's over it)
	var card_size := Vector2i(_panel.get_contents_minimum_size())
	var room := Vector2(window.get_visible_rect().size)
	var at := window.get_mouse_position() + OFFSET
	at.x = clampf(at.x, 0.0, maxf(0.0, room.x - card_size.x))
	if at.y + card_size.y > room.y:
		at.y = maxf(0.0, window.get_mouse_position().y - card_size.y - 6)  # (above the mouse, near the bottom)
	_panel.popup(Rect2i(Vector2i(at), card_size))


## Gone (the mouse moved on, or a click).
func hide_card() -> void:
	if _panel != null and is_instance_valid(_panel):
		_panel.get_parent().remove_child(_panel)
		_panel.queue_free()
	_panel = null
