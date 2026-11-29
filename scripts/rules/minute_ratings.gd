extends RefCounted
## The minute-by-minute ratings (분당 시청률, bundang sicheongnyul) in the top bar (beside the 시청률): Korean TV
## reports how many watched each minute, and brags about the peak minute. Ours is a live line
## for tonight, never a stress: its level is tonight's score so far (Ratings.score before the
## luck, which only ever climbs as the night happens), so it never falls because the PD did
## nothing. What airs bumps it up (a big moment, a card taken up, the cat's theft, first snow…),
## more when the camera's on whoever it's about, and a bump fades back to the level, never
## below it. The night's peak minute (the biggest bump over the level) is a small part of the
## 3am score. Shown in the top bar's units, so at rest the two say the same: a percent on TV,
## views on the phone stream, subscribers on the online video channel.
## (Part of the game's rules: pure functions and the tables they use. See ARCHITECTURE.md.)

const Ladder = preload("res://scripts/rules/ladder.gd")
const Ratings = preload("res://scripts/rules/ratings.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")

## How big a bump each kind of thing that airs gives (in the score's points), before the camera.
const BUMPS := {"moment": 1.0, "card": 0.8, "cat_stole": 0.7, "first_snow": 1.0, "full_house": 0.5, "table_game": 0.5,
	"cheered_on": 0.6, "cliffhanger": 1.0, "new_regular": 0.5}
const MOMENT_PER_SIZE := 0.2  # a big moment's bump grows with its size (3 is ordinary: 4 is 1.2, 5 is 1.4)
const ON_CAMERA := 1.3  # the camera on whoever it's about: a bigger bump
const HALF_LIFE := 6.0  # game minutes for a bump to fade to half
const FADED := 0.02  # a bump under this much is gone
const PEAK_SHARE := 0.5  # the peak minute's bump, as a part of the 3am score...
const PEAK_MOST := 1.0  # ...up to this much
const WORD := "분당 시청률"  # on TV
const VIEWS_WORD := "분당 조회수"  # off it
## The line's hover.
const MEANS := "Minute-by-minute ratings: Korean TV reports how many watched each minute, and the peak minute (분당 최고) is the one shows brag about. The line climbs with the night as it happens and never falls because you did nothing; what airs bumps it up (a big moment, a card taken up, the cat's theft, the first snow…), more if the camera's on whoever it's about, and a bump settles back. On TV it's the ratings; on the phone stream, the views the episode's on course for; on the channel, the subscribers. At rest it matches the figure beside it; a bump is how far over it a moment like that would take the episode. The peak's a small part of the episode's score."


## A bump: kind (BUMPS), at (the clock), words (what it was: "Ji-hoon's big moment"), whether
## the camera was on whoever it's about, and for a moment its size.
static func bump(kind: String, at: float, words: String, on_camera: bool = false, size: int = 0) -> Dictionary:
	var height := float(BUMPS.get(kind, 0.0))
	if kind == "moment" and size > 3:
		height += MOMENT_PER_SIZE * (size - 3)
	if on_camera:
		height *= ON_CAMERA
	return {"kind": kind, "at": at, "words": words, "camera": on_camera, "height": snappedf(height, 0.01)}


## What's left of a bump at this time (0 before it, and once it's faded).
static func left_of(one: Dictionary, at: float) -> float:
	var since := at - float(one["at"])
	if since < 0.0:
		return 0.0
	var left := float(one["height"]) * pow(0.5, since / HALF_LIFE)
	return left if left >= FADED else 0.0


## How far over the level the bumps lift the line at this time.
static func lift(bumps: Array, at: float) -> float:
	var total := 0.0
	for one in bumps:
		total += left_of(one, at)
	return total


## The line at this time: the level (tonight's score so far) and what's left of the bumps.
static func level(base: float, bumps: Array, at: float) -> float:
	return maxf(base, 0.0) + lift(bumps, at)


## The bump lifting it most at this time ({} for none): what the minute's about.
static func why(bumps: Array, at: float) -> Dictionary:
	var best := {}
	var most := 0.0
	for one in bumps:
		var left := left_of(one, at)
		if left > most:
			most = left
			best = one
	return best


## A minute of the line, for the graph and the peak: {"at", "base", "level", "why" (words)}.
static func sample(base: float, bumps: Array, at: float) -> Dictionary:
	return {"at": at, "base": snappedf(maxf(base, 0.0), 0.01), "level": snappedf(level(base, bumps, at), 0.01), "why": str(why(bumps, at).get("words", ""))}


## The night's peak minute: the one lifted most over its level ({} if nothing aired). The
## highest line is late anyway (the level climbs), so it's the bump that counts.
static func peak(samples: Array) -> Dictionary:
	var best := {}
	for one in samples:
		var over := float(one["level"]) - float(one["base"])
		if over >= FADED and (best.is_empty() or over > float(best["level"]) - float(best["base"])):
			best = one
	return best


## The peak's part of the 3am score: half its bump, up to a point.
static func peak_points(top: Dictionary) -> float:
	if top.is_empty():
		return 0.0
	return snappedf(clampf((float(top["level"]) - float(top["base"])) * PEAK_SHARE, 0.0, PEAK_MOST), 0.1)


## The peak in words, for the ratings' parts and the stats: "the peak minute, 11:42pm: Ji-hoon's big moment".
static func peak_words(top: Dictionary) -> String:
	if top.is_empty():
		return ""
	return "the peak minute, %s%s" % [NightRules.clock_text(int(top["at"])), (": " + str(top["why"])) if str(top["why"]) != "" else ""]


## The line's figure in the top bar's units, so at rest (level == base) it's the top bar's own
## number: "4.2%" on TV; on the phone stream the views the episode's on course for, "1.2K views";
## on the online video channel the subscribers it's on course for, "12.4K subscribers" (total:
## the channel's before tonight). A bump's added on top of the top bar's number without the
## views' little spread (Ladder._spread), so a bump always reads higher than the line at rest.
## base: the level under it (-1: the line's at rest).
static func figure(level_now: float, rung: String, base: float = -1.0, total: int = -1) -> String:
	var data := Ladder.rung(rung)
	if bool(data["percent"]):
		return Ratings.percent_text(level_now)
	var rest := base if base >= 0.0 else level_now
	var extra_views := maxf(level_now - rest, 0.0) * float(data.get("views_per_point", 0.0))
	if Ladder.counts_subscribers(rung) and total >= 0:
		var subscribed := Ladder.subscribers_after(total, rest, rung) + roundi(extra_views * float(data.get("subscribers", 0.0)))
		return "%s subscribers" % Ladder.short_number(subscribed)
	return "%s views" % Ladder.short_number(Ladder.views(rest, rung) + roundi(extra_views))


## What the graph calls it (Hangul, explained in rules/hangul.gd): 분당 시청률 on TV, 분당 조회수 on
## the phone stream, the channel's 구독자 (subscribers).
static func word(rung: String) -> String:
	if bool(Ladder.rung(rung)["percent"]):
		return WORD
	return Ladder.word(rung) if Ladder.counts_subscribers(rung) else VIEWS_WORD


## The graph hover's first line: "분당 시청률 · 4.2% · peak 11:42pm". base and total: as figure's.
static func heading(now: float, top: Dictionary, rung: String, base: float = -1.0, total: int = -1) -> String:
	var text := "%s · %s" % [word(rung), figure(now, rung, base, total)]
	if not top.is_empty():
		text += " · peak %s" % NightRules.clock_text(int(top["at"]))
	return text


## The hover: what it is, now, and the peak so far.
static func hover(now: float, top: Dictionary, rung: String, base: float = -1.0, total: int = -1) -> String:
	var lines := [MEANS, "Now: %s" % figure(now, rung, base, total)]
	if not top.is_empty():
		lines.append("Peak so far: %s at %s%s" % [figure(float(top["level"]), rung, float(top["base"]), total), NightRules.clock_text(int(top["at"])), (", " + str(top["why"])) if str(top["why"]) != "" else ""])
	return "\n".join(PackedStringArray(lines))


## A bump, for the log: "bump +1.3 Ji-hoon's big moment (on camera) at 11:42pm, the line at 6.1".
static func log_text(one: Dictionary, now: float) -> String:
	return "bump +%.2f %s%s at %s, the line at %.2f" % [float(one["height"]), one["words"], " (on camera)" if bool(one["camera"]) else "",
		NightRules.clock_text(int(one["at"])), now]
