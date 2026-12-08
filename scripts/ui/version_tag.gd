extends RefCounted
## The game's version as a small link ("v0.1.0 · early access", rules/version.gd), under the title
## screen's bars and at the foot of the menu: hovering it says when it was released and where its
## notes are; clicking opens them in the browser.

const Version = preload("res://scripts/rules/version.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const HoverCard = preload("res://scripts/ui/hover_card.gd")


static func make(font_size := 16) -> LinkButton:
	var link := LinkButton.new()
	link.name = "VersionTag"
	link.text = Version.label()
	link.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	link.add_theme_font_size_override("font_size", font_size)
	link.add_theme_color_override("font_color", Ktv.MUTED)
	link.add_theme_color_override("font_hover_color", Ktv.YELLOW)
	link.focus_mode = Control.FOCUS_NONE
	HoverCard.attach(link, Version.card())
	link.pressed.connect(open_notes)
	return link


static func open_notes() -> void:
	DebugLog.say("Menu", "Release notes opened: %s" % Version.notes_link())
	OS.shell_open(Version.notes_link())
