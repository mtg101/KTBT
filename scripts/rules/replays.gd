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

## The camera's tropes (Stage 3: docs/mockups/replay-tropes.html): the same frames played
## differently. A big moment's own replay takes the one its mood suits (style_for); three of the
## night's moments get one of their own: someone's first dish (the first bite), the bill fight (a
## freeze) and the cat's theft (CCTV). Each: its title card, what it means on hover, its sound.
const TROPES := {
	"replay": {"title": TITLE, "means": MEANS, "sound": "whoosh"},
	"triple": {"title": TITLE, "means": MEANS, "sound": "whoosh"},
	"first_bite": {"title": "첫 입 ▸ THE FIRST BITE", "sound": "tv_munch",
		"means": "첫 입 (cheot ip): the first bite: the cooking shows' slow, steamy close-up of someone's first taste."},
	"bite_triple": {"title": "첫 입 ▸ THE FIRST BITE", "sound": "tv_munch",
		"means": "첫 입 (cheot ip): the first bite: the cooking shows' slow, steamy close-up of someone's first taste, three times for a great one."},
	"freeze": {"title": "정지 ▸ FREEZE", "sound": "whoosh",
		"means": "정지 (jeongji): stopped: the picture slowed to the moment and frozen there, as variety shows do to point at it."},
	"reaction": {"title": "리액션 ▸ REACTION", "sound": "whoosh",
		"means": "리액션 (riaeksyeon): reaction: the studio's reaction cam, the listener's face in a box while the line plays."},
	"rewind": {"title": "◀◀ 방금 뭐라고?", "sound": "screen_tape",
		"means": "방금 뭐라고? (banggeum mworago?): what did they just say?: the tape rewound and the line played again, for a line the show can't believe."},
	"cctv": {"title": "관찰카메라 ▸ CCTV", "sound": "tv_tiptoe",
		"means": "관찰카메라 (gwanchal kamera): the observation camera: the shows that watch people (and pets) on hidden cameras, grainy, with a timestamp."},
	"pupil": {"title": "동공지진 ▸ PUPIL EARTHQUAKE", "sound": "tv_dugeun",
		"means": "동공지진 (donggong jijin): pupil earthquake: a crash zoom to someone's eyes, shaking, as they're caught out."},
	"reveal": {"title": "공개 ▸ REVEALED", "sound": "whoosh",
		"means": "공개 (gonggae): revealed: back from the break, the moment it cut away from, played again."},
	"cookie": {"title": "쿠키 영상 ▸ THE COOKIE", "sound": "tv_lonely",
		"means": "쿠키 영상 (kuki yeongsang): the cookie: a last few seconds after the credits, as films and dramas leave you; here, the tent as the night ends."},
}
## Seconds of frames each plays (before slowing).
const TROPE_SECONDS := {"replay": AUTO_SECONDS, "triple": AUTO_SECONDS, "first_bite": 2.0, "bite_triple": 2.0, "freeze": 2.0,
	"reaction": AUTO_SECONDS, "rewind": 2.5, "cctv": 4.0, "cookie": 3.0, "pupil": 1.0, "reveal": AUTO_SECONDS}
## The PD's camera board on the desk (8 Dec, the user: the replay moved down from the top bar,
## with a few more of the camera's tricks beside it: docs/mockups/desk-camera.html): these, in
## order, on A S D F G (bar/camera_board.gd), on whoever the camera's on; one wait (DESK_WAIT)
## after any of them. The rest stay the show's own (the first bite, CCTV, the rewind, the reveal).
const DESK_TROPES := ["replay", "freeze", "triple", "reaction", "pupil"]
const DESK_LABELS := {"replay": "Replay", "freeze": "Freeze", "triple": "Triple", "reaction": "React", "pupil": "Pupil quake"}
const TROPE_GAP := 60.0  # real seconds between any two the show plays by itself (one at a time, never two in a minute); the PD's button aside
const MOST_EACH := 2  # first bites, bill-fight freezes and CCTVs a night, each
const BITE_SPEED := 1.0 / 3.0  # the first bite: a third of the speed (8 frames a second: the cooking shows' stutter)
const BITE_WAIT := 2.5  # real seconds after someone's first dish lands before its first bite plays (it's on the table, they've a spoon)
const BITE_WINDOW := 15.0  # game minutes after someone's first dish that a big moment of theirs, a happy one, is that bite's (bite_triple)
const BITE_MOODS := ["warm", "funny", "sweet"]  # a big moment these, just after their first dish: a great first bite
const BITE_CAPTION := "첫 입…"
const BITE_CAPTIONS := ["첫 입…", "음…!", "맛있다!!"]  # the great one's three
const FREEZE_MOODS := ["funny"]  # a big moment that slows into a freeze frame
const FREEZE_HOLD := 2.0  # seconds held frozen, greyed, the stamp on it
const FREEZE_STAMP := "정지"
const REWIND_MOODS := ["awkward"]  # a big moment rewound: 방금 뭐라고?
const REWIND_SPEED := 4.0  # the tape rewinding: four times over
const REWIND_CAPTION := "방금 뭐라고?"
const BOX_CROP := Vector2i(40, 30)  # the reaction box: the listener's face, close (8 times: BOX_SCREEN)
const BOX_SCREEN := Vector2i(320, 240)
const FACE_UP := 25.0  # art pixels above someone's middle their face is (a person's 72 rows, head and neck the top 21: tools/art/people.py)
const BOX_LAG := 0.5  # the listener's face a beat behind the line (seconds)
const CCTV_WAIT := 1.0  # real seconds after the theft (the cat's in the frames, off with it)
const CCTV_CAPTION := "관찰카메라"
## The pupil earthquake (동공지진): the owner caught out (the only face the camera sees: the
## customers have their backs to it at the counter), when they notice the camera, or an awkward
## moment of theirs. A crash in, then a second on their eyes, shaking.
const PUPIL_MOODS := ["awkward"]  # a big moment about the owner, caught out
const PUPIL_WAIT := 0.8  # real seconds after the owner notices the camera (their face as it lands)
const PUPIL_CAPTION := "동공지진"
const CRASH_SECONDS := 0.5  # the crash in: its frames, at CRASH_SPEED
const CRASH_SPEED := 2.0
const EYES_CROP := Vector2i(32, 18)  # their eyes, the whole screen (35 times: whole pixels)
## After the break (잠시 후 공개: docs/mockups/mosaic-and-break.html, 3): once a night, the first
## size-5 moment cuts away at its height (frozen, the title slammed on), the sponsor's ad, then back
## with the moment played again (the reveal, in place of its replay); the night held all through.
const BREAK_SIZE := 5
const BREAK_TITLE := "잠시 후 공개!"
const BREAK_MEANS := "잠시 후 공개 (jamsi hu gonggae): revealed shortly: the show cutting to a break at the height of something, as Korean variety does."
const BREAK_CUT_SECONDS := 2.0  # the moment frozen, the title on it
const BREAK_AD_SECONDS := 4.0  # the sponsor's ad
const BREAK_AD_TAG := "광고 · CM"
const EYES_UP := 26.0  # art pixels above someone's middle their eyes are (row 10 of 72: tools/art/people.py)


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


## How many seconds of frames a trope called from the desk takes: the replay its DESK_SECONDS (a
## line and its reaction), the others their own.
static func desk_seconds(trope: String) -> float:
	return DESK_SECONDS if trope == "replay" else float(TROPE_SECONDS.get(trope, DESK_SECONDS))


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


## How long a frame stays up at a speed (SLOW unless said), for frames taken at fps a second.
static func frame_seconds(fps: int, speed: float = SLOW) -> float:
	return 1.0 / (maxf(float(fps), 1.0) * maxf(speed, 0.01))


## Which trope a big moment's own replay plays as: a happy one just after their first dish, the
## first bite's triple; a shock (or the biggest), the triple; awkward, rewound; funny, slowed into
## a freeze; anyone listening, the reaction box; else the plain replay.
static func style_for(facts: Dictionary, bitten_lately: bool, has_listener: bool, faces_us: bool = false) -> String:
	var mood := str(facts.get("mood", ""))
	if bitten_lately and BITE_MOODS.has(mood):
		return "bite_triple"
	if triple(facts):
		return "triple"
	if faces_us and PUPIL_MOODS.has(mood):
		return "pupil"
	if REWIND_MOODS.has(mood):
		return "rewind"
	if FREEZE_MOODS.has(mood):
		return "freeze"
	if has_listener:
		return "reaction"
	return "replay"


## Whether a big moment cuts to the break (once a night: had_one, tonight's been).
static func breaks(facts: Dictionary, had_one: bool) -> bool:
	return not had_one and int(facts.get("size", 0)) >= BREAK_SIZE


## Why one the show plays by itself can't go now ("" if it can): another's played within TROPE_GAP
## (real seconds: last_ms -1 for none yet), or this kind's had MOST_EACH tonight (played: how many).
static func trope_refusal(played: int, last_ms: int, now_ms: int, gap_seconds: float = TROPE_GAP) -> String:
	if last_ms >= 0 and now_ms - last_ms < int(gap_seconds * 1000.0):
		return "too_close"
	if played >= MOST_EACH:
		return "too_many"
	return ""


## The night's clock as CCTV's timestamp: "2026-12-05 23:41:07" (past midnight, still 24:xx-free: 00:12:30).
static func cctv_time(minutes: float, date: String) -> String:
	var seconds := int(fposmod(minutes, 1440.0) * 60.0)
	@warning_ignore("integer_division")
	return "%s %02d:%02d:%02d" % [date, seconds / 3600, (seconds / 60) % 60, seconds % 60]


## The beats a trope plays (see TROPES), from the frames held: each {"frames", "crop", "caption"}, and
## as it needs: "speed" (SLOW unless said), "hold" (seconds frozen on the last frame, greyed, "stamp"
## on it), "reverse" (played backwards: the tape rewinding), "look" ("vhs", "cctv"), "tag" (top right,
## for the speed's; "" none), "sparkle" (the first bite's steam and sparkle), "big_line" (the line big), "quake" (the picture shaking, ghosted: the pupil earthquake), "box"
## ({"crop", "lag" frames}: the listener's face from the same frames, a beat later). centre: whoever
## it's about, in art pixels; listener: the one listening (Vector2) or null.
static func trope_beats(trope: String, frames: Array, fps: int, facts: Dictionary, centre: Vector2, frame: Vector2i, listener: Variant = null) -> Array:
	var last := func(seconds: float) -> Array: return frames.slice(maxi(frames.size() - roundi(seconds * fps), 0))
	match trope:
		"triple":
			return beats(frames, fps, facts, centre, frame, true)
		"first_bite":
			return [{"frames": last.call(TROPE_SECONDS["first_bite"]), "crop": crop(centre, frame), "caption": BITE_CAPTION, "speed": BITE_SPEED, "sparkle": true}]
		"bite_triple":
			var out := []
			for k in TRIPLE_CROPS.size():
				out.append({"frames": last.call(TRIPLE_SECONDS), "crop": crop(centre, frame, TRIPLE_CROPS[k]), "caption": BITE_CAPTIONS[k], "speed": BITE_SPEED, "sparkle": true})
			return out
		"freeze":
			return [{"frames": last.call(TROPE_SECONDS["freeze"]), "crop": crop(centre, frame, TRIPLE_CROPS[0]), "caption": "", "hold": FREEZE_HOLD, "stamp": FREEZE_STAMP}]
		"rewind":
			var tape: Array = last.call(TROPE_SECONDS["rewind"])
			return [{"frames": tape, "crop": crop(centre, frame), "caption": "", "reverse": true, "speed": REWIND_SPEED, "look": "vhs", "tag": "◀◀ REW"},
				{"frames": tape, "crop": crop(centre, frame), "caption": REWIND_CAPTION, "big_line": true}]
		"reaction":
			var beat := {"frames": last.call(TROPE_SECONDS["reaction"]), "crop": crop(centre, frame), "caption": str(facts.get("hangul", ""))}
			if listener is Vector2:
				beat["box"] = {"crop": crop(listener, frame, BOX_CROP), "lag": roundi(BOX_LAG * fps)}
			return [beat]
		"cctv":
			return [{"frames": last.call(TROPE_SECONDS["cctv"]), "crop": crop(centre, frame, TRIPLE_CROPS[0]), "caption": "", "speed": 1.0, "look": "cctv", "tag": ""}]  # (its own ● REC over the picture)
		"reveal":  # (back from the break: the moment, three times, closer each time)
			return beats(frames, fps, facts, centre, frame, true)
		"pupil":  # (centre: their eyes)
			return [{"frames": last.call(CRASH_SECONDS), "crop": crop(centre, frame, TRIPLE_CROPS[1]), "caption": "", "speed": CRASH_SPEED, "tag": ""},
				{"frames": last.call(TROPE_SECONDS["pupil"]), "crop": crop(centre, frame, EYES_CROP), "caption": PUPIL_CAPTION, "speed": 1.0, "tag": "", "quake": true}]
		"cookie":  # (wide and slow, no caption: the tent, quiet)
			return [{"frames": last.call(TROPE_SECONDS["cookie"]), "crop": crop(centre, frame, TRIPLE_CROPS[0]), "caption": "", "tag": ""}]
	return beats(frames, fps, facts, centre, frame, false)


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


## How long a replay plays (seconds, before any time scale): its beats' frames at their speeds, and
## any freeze held.
static func length(beat_list: Array, fps: int) -> float:
	var total := 0.0
	for beat in beat_list:
		total += (beat["frames"] as Array).size() * frame_seconds(fps, float(beat.get("speed", SLOW))) + float(beat.get("hold", 0.0))
	return total
