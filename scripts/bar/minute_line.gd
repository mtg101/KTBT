extends RefCounted
## Tonight's minute-by-minute ratings (rules/minute_ratings.gd), as they happen: the bumps
## from what's aired, a sample each game minute (the level being tonight's score so far), and
## what's been counted, for the PD's desk's graph, the 3am score, the stats and the log.

const MinuteRatings = preload("res://scripts/rules/minute_ratings.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")

var bumps: Array = []  # MinuteRatings.bump, in order
var samples: Array = []  # MinuteRatings.sample, one a game minute from opening (to closing)
var once := {}  # what only bumps once a night ("card:phone:Ji-ho", "full_house")
var base := 0.0  # the level: tonight's score so far, as last told
var open := float(NightRules.OPEN_MINUTES)  # tonight's hours (game minutes): the line runs from opening...
var close := float(NightRules.CLOSE_MINUTES)  # ...to closing


## Something aired: its bump (MinuteRatings.bump's), unless it's one that only counts once
## (key) and has. Returns the bump, or {} if it didn't.
func add(kind: String, at: float, words: String, on_camera: bool = false, size: int = 0, key: String = "", b_cam: bool = false) -> Dictionary:
	if key != "":
		if once.has(key):
			return {}
		once[key] = true
	var one := MinuteRatings.bump(kind, at, words, on_camera, size, b_cam)
	if float(one["height"]) <= 0.0:
		return {}
	bumps.append(one)
	return one


## The clock's moved on: a sample for each whole minute since the last (until closing). Returns
## whether any were taken (the graph needs drawing again).
func tick(now: float, level_now: float) -> bool:
	base = level_now
	var next := open if samples.is_empty() else float(samples[-1]["at"]) + 1.0
	var took := false
	while next <= minf(floorf(now), close):
		samples.append(MinuteRatings.sample(base, bumps, next))
		next += 1.0
		took = true
	return took


## The line right now.
func now_level(now: float) -> float:
	return MinuteRatings.level(base, bumps, now)


## The peak so far ({} if nothing's aired).
func peak() -> Dictionary:
	return MinuteRatings.peak(samples)


## For the stats: {"peak" (its sample), "peak_words", "points", "bumps" (kind -> how many),
## "on_camera" (of them), "b_cam" (of them, caught on the B-cam), "highest" (the line's highest)}.
func counts() -> Dictionary:
	var kinds := {}
	var on := 0
	var b_cam := 0
	for one in bumps:
		b_cam += 1 if bool(one.get("b_cam", false)) else 0
		kinds[one["kind"]] = int(kinds.get(one["kind"], 0)) + 1
		on += 1 if bool(one["camera"]) else 0
	var highest := 0.0
	for one in samples:
		highest = maxf(highest, float(one["level"]))
	var top := peak()
	return {"peak": top.duplicate(), "peak_words": MinuteRatings.peak_words(top), "points": MinuteRatings.peak_points(top),
		"bumps": kinds, "on_camera": on, "b_cam": b_cam, "highest": snappedf(highest, 0.01)}
