extends RefCounted
## The show censoring its own guests (Stage 3 of the instant replays: docs/mockups/mosaic-and-break.html,
## 1 and 2): the bleep (삐—) over a sworn word on air (the content setting's list, ContentSetting.SWEARING:
## Family refuses them, so there it's none), and the mosaic (모자이크) over the labels of the drinks
## the show isn't paid by (rules/dish_art.gd draws it; the sponsor's own, visit.gd's, stays clear).
## On air only: a bubble, a replay's line, a caption, a post. The transcript, the show's script,
## keeps the word.

const ContentSetting = preload("res://scripts/rules/content_setting.gd")
const Text = preload("res://scripts/rules/text.gd")

const BLEEP := "삐—"
const BLEEP_MEANS := "삐 (ppi): beep: the TV's bleep over a sworn word (the show's broadcast standards)."
const MOSAIC_MEANS := "모자이크 (mojaikeu): mosaic: the TV's blur over a label the show isn't paid by."
const BLOCK := "14132a"  # the bleep's block
const PINK := "ff7eb6"  # its 삐—

static var _sworn: RegEx


## The sworn words in a text, in order: each {"word", "at", "length"} (whole words, any case, the
## longest first: "damn it" before "damn"; "hello" isn't "hell").
static func sworn(text: String) -> Array:
	if _sworn == null:
		var phrases := ContentSetting.SWEARING.duplicate()
		phrases.sort_custom(func(a, b): return str(a).length() > str(b).length())
		_sworn = RegEx.create_from_string("(?i)\\b(?:%s)\\b" % "|".join(PackedStringArray(phrases.map(func(p): return str(p).replace(" ", "\\s+")))))
	var out := []
	for found in _sworn.search_all(text):
		out.append({"word": found.get_string(), "at": found.get_start(), "length": found.get_end() - found.get_start()})
	return out


## A text as it goes on air (plain): each sworn word 삐—.
static func bleeped(text: String) -> String:
	var found := sworn(text)
	for k in range(found.size() - 1, -1, -1):
		text = text.left(int(found[k]["at"])) + BLEEP + text.substr(int(found[k]["at"]) + int(found[k]["length"]))
	return text


## A text for a bubble (BBCode, escaped): each sworn word a dark block with 삐— in pink.
static func bleeped_bbcode(text: String) -> String:
	var found := sworn(text)
	var out := ""
	var from := 0
	for each in found:
		out += Text.esc(text.substr(from, int(each["at"]) - from))
		out += "[bgcolor=#%s][color=#%s] %s [/color][/bgcolor]" % [BLOCK, PINK, BLEEP]
		from = int(each["at"]) + int(each["length"])
	return out + Text.esc(text.substr(from))

