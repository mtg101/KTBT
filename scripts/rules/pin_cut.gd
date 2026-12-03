extends RefCounted
## The PD's pins paying off on the night (PLAN's PD controls Stage 3). A pinned line is worth
## keeping if it was a big moment's line, took up one of the PD's cards, or the camera was on
## whoever said it; any other line's an ordinary one. Pinning a line bumps the minute line (a
## full bump for one worth keeping, a small one otherwise: MinuteRatings' "pin" and "pin_small"),
## once a line. At 3am the PD picks how tonight goes out (ui/cut_choice.gd): the writers' cut, a
## steady part of the rating whatever was pinned, or theirs, from their pins (more than the
## writers' for good ones, less for ordinary ones: a bet); never waiting, the writers' goes out.
## Whichever's picked is where tomorrow's "Previously on…" starts (Story.cut_pins). Each pin kept
## becomes a clip (클립) the channel puts out, with views (online, so on every rung, TV too).
## (Part of the game's rules: pure functions and the tables they use, with any dice rolls passed
## in, so they can be tested on their own. See ARCHITECTURE.md.)

const Ladder = preload("res://scripts/rules/ladder.gd")
const Names = preload("res://scripts/rules/names.gd")

const WRITERS := 0.4  # the writers' cut: steady, whatever was pinned (Stage 6's real-AI season: halved, with the rest, as the crew had it every night)
const WORTH_KEEPING := 0.3  # your cut: each pin worth keeping (two beat the writers')...
const ORDINARY := 0.05  # ...and each ordinary one
const SECONDS := 10.0  # how long the choice waits before the writers' cut goes out

## Why a line's worth keeping, in words (for the hovers, the log and the stats).
const WHY := {"moment": "a big moment's line", "card": "a line that took up one of your cards", "camera": "the camera was on them", "ordinary": "an ordinary line"}

## A clip's views a point of the night's rating, by rung (clips are online: views everywhere),
## for one worth keeping; an ordinary one gets CLIP_ORDINARY of that.
const CLIP_VIEWS := {"phone": 60.0, "video": 500.0, "network": 4000.0}
const CLIP_ORDINARY := 0.3
const CLIP_SPREAD := 0.4  # views from 0.8 to 1.2 of that
const CLIP_SECONDS := [8, 50]  # a clip's length, shortest and longest...
const CLIP_KEEPING_SECONDS := 25  # ...a line worth keeping's at least this
const WORD := "클립"


## Why a pinned line's worth keeping ("moment", "card" or "camera"), or "ordinary". line: as
## pinned ({"speaker", "text", "on_camera"}); moments: tonight's big_moment events ({"who",
## "said"}); card_lines: the lines that took up a card ({"who", "text"}).
static func why(line: Dictionary, moments: Array, card_lines: Array) -> String:
	var speaker := str(line.get("speaker", ""))
	var said := str(line.get("text", ""))
	if moments.any(func(m): return str(m.get("who", "")) == speaker and str(m.get("said", "")) == said):
		return "moment"
	if card_lines.any(func(c): return str(c.get("who", "")) == speaker and str(c.get("text", "")) == said):
		return "card"
	if bool(line.get("on_camera", false)):
		return "camera"
	return "ordinary"


static func worth_keeping(reason: String) -> bool:
	return reason != "ordinary"


## The minute line's bump for a line just pinned: "pin" (worth keeping) or "pin_small".
static func bump_kind(reason: String) -> String:
	return "pin" if worth_keeping(reason) else "pin_small"


## The pins kept, each with why it's worth keeping (or not): [{"speaker", "text", "at", "why"}].
static func judged(pins: Array, moments: Array, card_lines: Array) -> Array:
	return pins.map(func(p): return {"speaker": str(p.get("speaker", "")), "text": str(p.get("text", "")), "at": int(p.get("at", -1)),
		"why": why(p, moments, card_lines)})


## What your cut would add to the rating, from the pins (judged's).
static func yours(pins: Array) -> float:
	var points := 0.0
	for pin in pins:
		points += WORTH_KEEPING if worth_keeping(str(pin.get("why", "ordinary"))) else ORDINARY
	return snappedf(points, 0.1)


## How many of the pins are worth keeping.
static func good(pins: Array) -> int:
	return pins.filter(func(p): return worth_keeping(str(p.get("why", "ordinary")))).size()


## Tonight's cut: by "writers" or "pd", how it was picked ("click", "time" (the writers', the
## choice ran out), "crew" (the autopilot), "none" (no pins: nothing to pick)), its points and
## its words for the rating's parts, and the pins (judged's).
static func cut(by: String, how: String, pins: Array) -> Dictionary:
	var mine := by == "pd" and not pins.is_empty()
	var points := yours(pins) if mine else WRITERS
	var words := ("your cut (%d of %d pins worth keeping)" % [good(pins), pins.size()]) if mine else "the writers' cut"
	return {"by": "pd" if mine else "writers", "how": how, "points": points, "words": words, "pins": pins.duplicate(true)}


## The autopilot PD's pick: its own cut only when it beats the writers' (yours over WRITERS), as a
## PD would; it sent its own with two pins or more, and tied or lost every night (3 Dec).
static func crew_pick(pins: Array) -> String:
	return "pd" if yours(pins) > WRITERS else "writers"


## Tonight's clips, one a pin kept: [{"speaker", "text", "why", "views", "seconds", "best"}],
## the most watched marked "best". rating: tonight's score; dice: the night's own.
static func clips(pins: Array, rating: float, rung: String, dice: RandomNumberGenerator) -> Array:
	var per_point := float(CLIP_VIEWS.get(str(Ladder.rung(rung)["id"]), CLIP_VIEWS["phone"]))
	var made: Array = []
	for pin in pins:
		var keeping := worth_keeping(str(pin.get("why", "ordinary")))
		var raw := maxf(rating, 0.5) * per_point * (1.0 if keeping else CLIP_ORDINARY) * (1.0 - CLIP_SPREAD / 2.0 + CLIP_SPREAD * dice.randf())
		var views := int(roundf(raw / 100.0) * 100.0) if raw >= 10000.0 else int(roundf(raw / 10.0) * 10.0)
		var length := dice.randi_range(int(CLIP_SECONDS[0]), int(CLIP_SECONDS[1]))
		if keeping:
			length = maxi(length, CLIP_KEEPING_SECONDS)
		made.append({"speaker": str(pin.get("speaker", "")), "text": str(pin.get("text", "")), "why": str(pin.get("why", "ordinary")),
			"views": maxi(views, 10), "seconds": length, "best": false})
	var top := -1
	for k in made.size():
		if top < 0 or int(made[k]["views"]) > int(made[top]["views"]):
			top = k
	if top >= 0:
		made[top]["best"] = true
	return made


## The most watched clip ({} for none).
static func best(made: Array) -> Dictionary:
	for clip in made:
		if bool(clip.get("best", false)):
			return clip
	return {}


## "3.4K views"
static func views_text(clip: Dictionary) -> String:
	return "%s views" % Ladder.short_number(int(clip.get("views", 0)))


## "0:42"
static func length_text(clip: Dictionary) -> String:
	var seconds := int(clip.get("seconds", 0))
	@warning_ignore("integer_division")
	return "%d:%02d" % [seconds / 60, seconds % 60]


## A clip's hover: what it was, and why it did as well as it did.
static func clip_tip(clip: Dictionary) -> String:
	var reason := str(clip.get("why", "ordinary"))
	var how := "worth keeping (%s), so it drew a crowd" % WHY[reason] if worth_keeping(reason) else "%s, so fewer watched it" % WHY[reason]
	return "%s: a clip (%s, keullip) the channel put out of %s's line, one of your pins. %s · %s%s." % [WORD, WORD, Names.given_name(str(clip.get("speaker", ""))),
		views_text(clip), how, " · the most watched tonight" if bool(clip.get("best", false)) else ""]


## For the log and the stats: "your cut (+1.3, clicked) · pins: Soo-ah (a big moment's line), ...".
static func log_text(chosen: Dictionary) -> String:
	var how := str({"click": "clicked", "time": "the choice ran out", "crew": "the crew's pick", "none": "no pins to cut from"}.get(str(chosen.get("how", "")), str(chosen.get("how", ""))))
	var pins: Array = chosen.get("pins", [])
	var listed := " · pins: %s" % ", ".join(PackedStringArray(pins.map(func(p): return "%s (%s)" % [Names.given_name(str(p["speaker"])), WHY.get(str(p["why"]), "?")]))) if not pins.is_empty() else ""
	return "%s (+%.1f, %s)%s" % [chosen.get("words", ""), float(chosen.get("points", 0.0)), how, listed]
