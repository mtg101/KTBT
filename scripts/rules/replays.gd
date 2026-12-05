extends RefCounted
## The instant replay's rules (다시 보기: bar/replays.gd plays them, ui/replay_screen.gd shows them):
## when a big moment gets one by itself, how many a night, the PD's button's wait, how slow, how
## close (the crop of the recorder's frames, at whole art pixels), and which get the triple replay
## (the same second three times, closer each time: the big reactions, the triple-뭐야).
## Decided with the user, 5 Dec (PLAN): after the night's big moments by itself, 3 at most; the
## desk's button the last 4 seconds on whoever the camera's on, then a minute's wait; half speed.

const SLOW := 0.5  # a replay plays at half speed (24 frames a second: still 12 a second)
const AUTO_SECONDS := 3.0  # a big moment's replay: the last 3 seconds before it aired (6 seconds played)
const DESK_SECONDS := 4.0  # the PD's button: the last 4 seconds (a line and its reaction)
const TRIPLE_SECONDS := 1.0  # the triple replay: the last second, three times
const MOST_AUTO := 3  # big moments replayed by themselves a night (a fourth goes without)
const AUTO_GAP := 20.0  # game minutes between them at the least
const DESK_WAIT := 60.0  # real seconds after the PD's replay before the button's back
const AIM_DOWN := 15.0  # art pixels below someone's middle the crop's centred: their face, not the tarp over them
const LINE_MOST := 80  # characters of the line under the replay: one row (longer, cut at a word, with …)
const MIN_FRAMES := 6  # fewer frames than this held (just opened, no screen): no replay
const SCREEN := Vector2i(1120, 630)  # the replay's frame on screen
## The crops, in art pixels, each a whole number of times into SCREEN: the replay's (7 times), and the
## triple's three beats, wide to close (5, 7 and 10 times).
const CROP := Vector2i(160, 90)
const TRIPLE_CROPS := [Vector2i(224, 126), Vector2i(160, 90), Vector2i(112, 63)]
const TRIPLE_MOODS := ["shock"]  # the moods that get the triple replay (and any moment of size 5)
const MWOYA := ["뭐야?", "뭐야??", "뭐야???"]  # the triple's captions for a shock
const TITLE := "다시 보기 ▸ REPLAY"
const MEANS := "다시 보기 (dasi bogi): watch it again: Korean TV's instant replay of a big moment, slowed and closer."


## Whether a big moment (its event's facts) gets a replay by itself: "" if it does, or why not
## ("small": under a caption's size; "too_many": MOST_AUTO tonight already; "too_soon": within
## AUTO_GAP game minutes of the last).
static func auto_refusal(facts: Dictionary, played: int, last_at: float, now: float) -> String:
	if int(facts.get("size", 0)) < 4:
		return "small"
	if played >= MOST_AUTO:
		return "too_many"
	if last_at >= 0.0 and now - last_at < AUTO_GAP:
		return "too_soon"
	return ""


## Whether a big moment gets the triple replay: a shock, or the biggest a moment can be.
static func triple(facts: Dictionary) -> bool:
	return TRIPLE_MOODS.has(str(facts.get("mood", ""))) or int(facts.get("size", 0)) >= 5


## The triple's three captions, rising: 뭐야? 뭐야?? 뭐야??? for a shock, otherwise the moment's own
## Hangul, louder each time.
static func triple_captions(facts: Dictionary) -> Array:
	if str(facts.get("mood", "")) == "shock" or str(facts.get("hangul", "")) == "":
		return MWOYA.duplicate()
	var words := str(facts["hangul"]).trim_suffix("!").trim_suffix("?")
	return [words, words + "!", words + "!!"]


## The crop of a frame (frame: its size, in art pixels) as big as size, round a point (art pixels),
## kept inside the frame, on whole pixels. Its zoom on screen: SCREEN.x / size.x.
static func crop(centre: Vector2, frame: Vector2i, size: Vector2i = CROP) -> Rect2i:
	var x := clampi(roundi(centre.x - size.x / 2.0), 0, maxi(frame.x - size.x, 0))
	var y := clampi(roundi(centre.y - size.y / 2.0), 0, maxi(frame.y - size.y, 0))
	return Rect2i(x, y, mini(size.x, frame.x), mini(size.y, frame.y))


## The line under the replay, on one row: cut at a word, with …, past LINE_MOST.
static func short_line(text: String) -> String:
	if text.length() <= LINE_MOST:
		return text
	var cut := text.left(LINE_MOST - 1)
	var space := cut.rfind(" ")
	return (cut.left(space) if space > LINE_MOST / 2.0 else cut).rstrip(" ,.;:") + "…"


## A point on the window (global) in the frame's art pixels, the stage's top left at within.
static func to_art(point: Vector2, within: Vector2, pixel: int) -> Vector2:
	return (point - within) / float(pixel)


## How long a frame stays up at SLOW, for frames taken at fps a second.
static func frame_seconds(fps: int) -> float:
	return 1.0 / (maxf(float(fps), 1.0) * SLOW)


## The beats a replay plays: [{"frames", "crop", "caption"}]. One, slowed and close, or for the
## triple three of the last second, wide to close, a caption each (the one beat's caption: the
## moment's Hangul).
static func beats(frames: Array, fps: int, facts: Dictionary, centre: Vector2, frame: Vector2i, three: bool) -> Array:
	if not three:
		return [{"frames": frames, "crop": crop(centre, frame), "caption": str(facts.get("hangul", ""))}]
	var last: Array = frames.slice(maxi(frames.size() - roundi(TRIPLE_SECONDS * fps), 0))
	var captions := triple_captions(facts)
	var out := []
	for k in TRIPLE_CROPS.size():
		out.append({"frames": last, "crop": crop(centre, frame, TRIPLE_CROPS[k]), "caption": str(captions[k])})
	return out


## How long a replay plays (seconds, before any time scale): its beats' frames at SLOW.
static func length(beat_list: Array, fps: int) -> float:
	var total := 0
	for beat in beat_list:
		total += (beat["frames"] as Array).size()
	return total * frame_seconds(fps)
