extends PanelContainer
## The note after Share ▸ (docs/mockups/share.html, 4): "✓ Saved to Downloads\KTBT", the files'
## names, and Open the folder ▸ (it opens with them selected). Over everything, bottom right, for
## a few seconds (Share.NOTE_SECONDS, real time), kept while it's hovered; a click on it opens the
## folder too. Or why nothing was saved.

const Ktv = preload("res://scripts/ui/ktv_style.gd")
const Share = preload("res://scripts/rules/share.gd")

const GOOD := Color("6fe3b5")
const BAD := Color("ff7e7e")

signal open_folder

var said := ""  # the note's first line (for the tests)
var _left := Share.NOTE_SECONDS
var _hovered := false


## saved: the files' names ([] if none), where: how the folder's named ("Downloads\KTBT"), why:
## why not, if nothing was (or what's missing, beside what was); busy: what's being made, till it's done.
func setup(saved: Array, where: String, why: String = "", busy: String = "") -> void:
	name = "ShareNote"
	z_index = 120
	mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Ktv.PANEL
	style.border_color = Ktv.YELLOW if busy != "" else (GOOD if not saved.is_empty() else BAD)
	style.border_width_left = 5
	style.set_corner_radius_all(4)
	style.set_content_margin_all(14)
	style.shadow_color = Ktv.SHADOW
	style.shadow_size = 6
	add_theme_stylebox_override("panel", style)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 4)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lines)
	if busy != "":
		said = busy
		_left = 600.0  # (till the done note takes its place)
	else:
		said = ("✓ Saved to %s" % where) if not saved.is_empty() else ("Not saved: %s" % why)
	var first := Ktv.label(said, 20, Ktv.CREAM)
	first.name = "ShareSaid"
	lines.add_child(first)
	if not saved.is_empty():
		var names := Ktv.label(" · ".join(PackedStringArray(saved)), 15, Ktv.MUTED)
		names.name = "ShareFiles"
		names.custom_minimum_size = Vector2(520, 0)
		names.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(names)
		if why != "":  # (saved, but not everything: say what's missing)
			var missing := Ktv.label(why, 14, Ktv.YELLOW)
			missing.name = "ShareMissing"
			missing.custom_minimum_size = Vector2(520, 0)
			missing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lines.add_child(missing)
		var open := LinkButton.new()
		open.name = "ShareOpen"
		open.text = "Open the folder ▸"
		open.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
		open.add_theme_color_override("font_color", Ktv.ORANGE)
		open.add_theme_color_override("font_hover_color", Ktv.YELLOW)
		open.focus_mode = Control.FOCUS_NONE
		open.pressed.connect(func(): open_folder.emit())
		lines.add_child(open)
	mouse_entered.connect(func(): _hovered = true)
	mouse_exited.connect(func(): _hovered = false)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		open_folder.emit()


func _process(delta: float) -> void:
	if _hovered:
		return
	_left -= delta / maxf(Engine.time_scale, 0.01)  # (real seconds, whatever the game's speed)
	if _left <= 0.0:
		set_process(false)
		var fade := create_tween()
		fade.tween_property(self, "modulate:a", 0.0, 0.4)
		fade.tween_callback(queue_free)
