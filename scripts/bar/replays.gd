extends RefCounted
## The instant replays (다시 보기): a big moment played again on TV, slowed and close, from the
## recorder's frames (bar/recorder.gd), over the tent with the night held while it plays (the clock
## and the talk wait: night.held). By itself after a big moment's caption (a shock, or the biggest,
## as the triple replay), 3 at most a night; and when the PD calls one from the desk's camera board
## (bar/camera_board.gd, 8 Dec: the replay, a freeze, the triple, the reaction box or the pupil
## earthquake, on whoever the camera's on), then a minute's wait for them all. The crew's PD in a
## batch calls one now and then (autopilot.gd replay_due). The rules are in
## rules/replays.gd, the screen ui/replay_screen.gd. Each one's an event ("replay": the minute line's
## small bump, the timeline), counted (night.stats.replays), logged and in the transcript. No frames
## (headless, as the tests run, or the night just opened): none, counted.
## The camera's tropes (Stage 3) are the same frames played differently: a big moment's own replay
## plays as its mood suits (Replays.style_for: the triple, rewound, a freeze, the reaction box), and
## someone's first dish gets the first bite, the bill fight a freeze, the cat's theft CCTV, two of
## each a night at most; any two the show plays by itself a minute apart (Replays.TROPE_GAP).

const Night = preload("res://scripts/bar/night.gd")
const Replays = preload("res://scripts/rules/replays.gd")
const SoundRecorder = preload("res://scripts/bar/sound_recorder.gd")
const ReplayScreen = preload("res://scripts/ui/replay_screen.gd")
const BreakScreen = preload("res://scripts/ui/break_screen.gd")
const Plants = preload("res://scripts/rules/plants.gd")
const Recorder = preload("res://scripts/bar/recorder.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const Names = preload("res://scripts/rules/names.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const Censor = preload("res://scripts/rules/censor.gd")
const DebugLog = preload("res://scripts/debug_log.gd")


var night: Night
var host: Control  # the tent's scene: the screen goes over it
var recorder: Callable  # () -> Recorder: tonight's
var stage_at: Callable  # () -> Vector2: the stage's top left on the window
var aim: Callable  # (who) -> Vector2 on the window, or null (gone)
var camera_who: Callable  # () -> String: whoever the camera's following ("" for nobody)
var clock: Callable  # () -> float: the night's clock (game minutes)
var event: Callable  # (kind, facts): a night event
var narrate: Callable  # (text): a line of narration
var sting: Callable  # (sound): a sound over the tent
var scaled: Callable = func(seconds: float) -> float: return seconds  # the tent's time scale (tests)
var autopilot: Callable = func(): return null  # () -> the crew's PD, or null
var cat_at: Callable = func(): return null  # () -> the cat's spot on the window (Vector2), or null (not on stage)
var playing: ReplayScreen  # the replay on screen, or null
var share := Callable()  # (aired): Share ▸ on the replay screen (bar/share.gd), if wired
var moment_id: Callable = func() -> int: return 0  # () -> a new replay's id (bar/tonights_moments.gd's)
var kept := Callable()  # (aired, by_itself): a replay that's played, kept for the Moments tab, if wired
var on_break: BreakScreen  # the break on screen (잠시 후 공개), or null
var _had_break := false  # tonight's been (once a night)
var _last_auto_at := -1.0
var _desk_ready_ms := 0
var _last_ms := -1  # when the last one started (real msec), for TROPE_GAP; -1 none yet tonight
var _cookie := {}  # the night's last seconds, kept as it closes (before the recorder stops): {"frames", "fps", "size", "centre", "on"}
var _first_dish := {}  # name -> the clock when their first dish landed (a happy big moment soon after: their first bite's)


## A new night: none replayed yet.
func new_night() -> void:
	_last_auto_at = -1.0
	_desk_ready_ms = 0
	_last_ms = -1
	_first_dish = {}
	_had_break = false
	if on_break != null and is_instance_valid(on_break):
		on_break.end(true)
	if playing != null and is_instance_valid(playing):
		playing.end(true)


func _count(what: String, by: int = 1) -> void:
	night.stats.replays[what] = int(night.stats.replays.get(what, 0)) + by


## The night's events' listener: a big moment gets its replay by itself (Replays.auto_refusal),
## once its caption's had its time (and the pose it set off is in the frames).
func on_event(kind: String, facts: Dictionary, _about: Variant, _spot: Vector2) -> void:
	match kind:
		"dish_served":
			if int(facts.get("food_served", 0)) == 1:  # (their first food: the first bite)
				_first_dish[str(facts.get("name", ""))] = float(clock.call())
				_trope_after("first_bite", str(facts.get("name", "")), facts, Replays.BITE_WAIT)
			return
		"bill_fight":
			_trope_after("freeze", str(facts.get("name", "")), facts, Captions.REACTION_SECONDS)
			return
		"cat_stole":
			_trope_after("cctv", str(facts.get("name", "")), facts, Replays.CCTV_WAIT)
			return
		"owner_noticed_camera":  # (caught out: the pupil earthquake)
			_trope_after("pupil", str(facts.get("name", "")), facts, Replays.PUPIL_WAIT)
			return
		"big_moment":
			pass
		_:
			return
	var refusal := Replays.auto_refusal(facts, int(night.stats.replays.get("auto", 0)), _last_auto_at, clock.call())
	if refusal != "":
		_count(refusal)
		DebugLog.say("Replay", "none for %s's big moment: %s" % [facts.get("who", "?"), refusal])
		return
	_last_auto_at = clock.call()
	await host.get_tree().create_timer(scaled.call(Captions.REACTION_SECONDS)).timeout
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	var who := str(facts.get("who", ""))
	var bitten := _first_dish.has(who) and float(clock.call()) - float(_first_dish[who]) <= Replays.BITE_WINDOW
	var style := Replays.style_for(facts, bitten, _listener(facts) != "", _faces_us(who))
	if Replays.breaks(facts, _had_break):  # (잠시 후 공개: then back, the reveal)
		var cut: bool = await cut_to_break(who, facts)
		if cut:
			if not is_instance_valid(host) or not host.is_inside_tree():
				return
			if not play("auto", who, facts, float(Replays.TROPE_SECONDS["reveal"]), "reveal"):
				night.held = false  # (no reveal after all: the night carries on)
			return
	play("auto", who, facts, float(Replays.TROPE_SECONDS[style]), style)


## After the break (잠시 후 공개): the moment frozen at its height, the title on it, then tonight's
## sponsor's ad; the night held (and left held for the reveal that follows: play). False (and
## nothing held) if there's no frame, one's on screen, or another played within the minute.
func cut_to_break(who: String, facts: Dictionary) -> bool:
	if (playing != null and is_instance_valid(playing)) or _last_ms >= 0 and Time.get_ticks_msec() - _last_ms < int(scaled.call(Replays.TROPE_GAP) * 1000.0):
		_count("break_too_close")
		return false
	var rec: Recorder = recorder.call()
	var frames: Array = rec.last(Replays.TROPE_SECONDS["reveal"]) if rec != null else []
	if frames.size() < Replays.MIN_FRAMES:
		return false
	_had_break = true
	var sponsor := sponsor_tonight()
	var said := Censor.bleeped(str(facts.get("said", "")))
	var half := said.split(" ").slice(0, maxi(1, ceili(said.split(" ").size() / 2.0)))
	var cut_line := ("%s «%s—»" % [_shown(who).to_upper(), " ".join(half).rstrip(".,!?…")]) if said != "" else ""
	on_break = BreakScreen.new()
	on_break.time_scale = scaled.call(1.0)
	on_break.sting = sting
	on_break.setup(frames[-1], Replays.crop(_art_spot(who, Vector2(rec.size) / 2.0), rec.size), cut_line, sponsor)
	host.add_child(on_break)
	night.held = true
	sting.call("dun")
	_count("break")
	event.call("replay", {"who": who, "how": "auto", "trope": "break", "triple": false, "mood": str(facts.get("mood", "")), "frames": 1, "n": int(night.stats.replays.get("auto", 0))})
	narrate.call("잠시 후 공개: at the height of %s moment, the show cuts to a break. A word from %s." % ["the tent's" if who == "" else ("the owner's" if _shown(who) == "the owner" else _shown(who) + "'s"), sponsor.get("name", "our sponsor")])
	DebugLog.say("Replay", "after the break: %s's moment (size %d) cut away, %s's ad" % [who, int(facts.get("size", 0)), sponsor.get("name", "?")])
	var skipped: bool = await on_break.finished
	on_break = null
	if skipped:
		_count("break_skipped")
	return true


## Tonight's sponsor: the one the PD's PPL card put on a table, or (before it's played) one of them.
func sponsor_tonight() -> Dictionary:
	for played in night.events.of_kind("plant_played"):
		if str(played.get("card", "")) == "ppl" and not Plants.sponsor_of(str(played.get("what", ""))).is_empty():
			return Plants.sponsor_of(str(played.get("what", "")))
	var ids := Plants.SPONSORS.keys()
	return Plants.SPONSORS[ids[randi() % ids.size()]]


## One of the night's own moments' tropes (the first bite, the bill fight's freeze, the cat on
## CCTV), a moment after it: two of each a night, a minute after any other (counted if not).
func _trope_after(trope: String, who: String, facts: Dictionary, wait: float) -> void:
	var refusal := Replays.trope_refusal(int(night.stats.replays.get(trope, 0)), _last_ms, Time.get_ticks_msec(), scaled.call(Replays.TROPE_GAP))
	if refusal != "":
		_count(trope + "_" + refusal)
		DebugLog.say("Replay", "no %s for %s: %s" % [trope, who, refusal])
		return
	await host.get_tree().create_timer(scaled.call(wait)).timeout
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	play("auto", who, facts, float(Replays.TROPE_SECONDS[trope]), trope)


## Whether the camera sees someone's face: the owner's, on stage (the customers at the counter
## have their backs to it).
func _faces_us(who: String) -> bool:
	return who != "" and not night.owner.is_empty() and who == str(night.owner["name"]) and aim.call(who) is Vector2


## Whoever's listening to a big moment's speaker (its chat's others: the first on stage), or "".
func _listener(facts: Dictionary) -> String:
	for each in facts.get("with", []):
		if str(each) != str(facts.get("who", "")) and aim.call(str(each)) is Vector2:
			return str(each)
	return ""


## Someone's name as the screen says it: "the owner", or their given name.
func _shown(who: String) -> String:
	if who == "":
		return ""
	if not night.owner.is_empty() and who == str(night.owner["name"]):
		return "the owner"
	return Names.given_name(who)


## One of the camera board's tropes (Replays.DESK_TROPES: bar/camera_board.gd) called, by the PD
## ("pd") or the crew ("crew"): the last seconds on whoever the camera's on (or whoever spoke
## last). False if it can't go (desk_refusal: the crew have the desk, still waiting, one's
## playing, no face or no listener for it) or there are no frames. Then a wait for them all.
func desk_press(by: String = "pd", trope: String = "replay") -> bool:
	var refusal := desk_refusal(trope, by)
	if refusal != "":
		_count("waiting" if refusal == "waiting" else "desk_" + refusal)
		DebugLog.say("Replay", "the desk's %s not played: %s" % [trope, DESK_REFUSALS.get(refusal, refusal)])
		return false
	var who := desk_who()
	if not play("crew" if by == "crew" else "desk", who, desk_facts(who), Replays.desk_seconds(trope), trope):
		return false
	_desk_ready_ms = Time.get_ticks_msec() + int(scaled.call(Replays.DESK_WAIT) * 1000.0)
	return true


## Why the desk's trope can't be called now ("" if it can): "crew" (they have the desk: a
## player's press), "waiting" (DESK_WAIT after the last), "playing" (one's on), "no_face" (the
## pupil earthquake: the camera's not on the owner, on stage), "no_listener" (the reaction:
## nobody's been talking with them), "no_such" (not one of the desk's).
func desk_refusal(trope: String, by: String = "pd") -> String:
	if not Replays.DESK_TROPES.has(trope):
		return "no_such"
	if by != "crew" and autopilot.call() != null:
		return "crew"
	if wait_left() > 0:
		return "waiting"
	if playing != null and is_instance_valid(playing):
		return "playing"
	var who := desk_who()
	if trope == "pupil" and not _faces_us(who):
		return "no_face"
	if trope == "reaction" and _listener(desk_facts(who)) == "":
		return "no_listener"
	return ""


const DESK_REFUSALS := {"crew": "the crew have the desk", "waiting": "still waiting", "playing": "one's on TV now",
	"no_face": "the camera's not on the owner's face (the customers have their backs to it)", "no_listener": "nobody's been talking with them",
	"no_such": "not one of the desk's"}


## Whole seconds till the desk's tropes are back (0: ready).
func wait_left() -> int:
	return maxi(0, ceili((_desk_ready_ms - Time.get_ticks_msec()) / 1000.0))


## Who the desk's trope is on: whoever the camera's following, or else whoever spoke last.
func desk_who() -> String:
	var who: String = camera_who.call()
	if who == "" and not night.said.is_empty():
		who = str(night.said[-1].get("speaker", ""))
	return who


## What the desk's trope knows of them: their last line ("said") and who they've been talking with
## lately ("with": the others in the last DESK_LINES lines, latest first, for the reaction's box).
func desk_facts(who: String) -> Dictionary:
	var said := ""
	var with: Array = []
	for i in range(night.said.size() - 1, maxi(-1, night.said.size() - 1 - DESK_LINES), -1):
		var speaker := str(night.said[i].get("speaker", ""))
		if speaker == who and said == "":
			said = str(night.said[i].get("text", ""))
		elif speaker != who and speaker != "" and not with.has(speaker):
			with.append(speaker)
	return {"who": who, "said": said, "with": with}


const DESK_LINES := 8  # the lines looked back over for who they've been talking with


## Plays a replay (how: "auto", "desk" or "crew") of the last seconds, on who, the night held
## until it's done, as a trope (Replays.TROPES: "" for the plain replay, or the triple for a big
## moment that's one by itself). False (counted) if there aren't the frames, one's playing already,
## or (by itself) another started within the minute.
func play(how: String, who: String, facts: Dictionary, seconds: float, trope: String = "") -> bool:
	if playing != null and is_instance_valid(playing):
		_count("busy")
		return false
	if how == "auto" and _last_ms >= 0 and Time.get_ticks_msec() - _last_ms < int(scaled.call(Replays.TROPE_GAP) * 1000.0):
		_count("too_close")
		DebugLog.say("Replay", "no %s of %s: another played within the minute" % [trope if trope != "" else "replay", who])
		return false
	if trope == "":
		trope = "triple" if how == "auto" and Replays.triple(facts) else "replay"
	if trope == "pupil" and not _faces_us(who):  # (their eyes, or nothing)
		_count("pupil_no_face")
		DebugLog.say("Replay", "no pupil earthquake for %s: not the owner on stage" % who)
		return false
	var rec: Recorder = recorder.call()
	var frames: Array = rec.last(seconds) if rec != null else []
	var stamps := rec.last_stamps(seconds) if rec != null else PackedFloat64Array()
	if frames.size() < Replays.MIN_FRAMES:
		_count("no_frames")
		DebugLog.say("Replay", "no %s %s of %s: %d frames held" % [how, trope, who if who != "" else "the tent", frames.size()])
		return false
	var centre := _art_spot(who, Vector2(rec.size) / 2.0)
	if trope == "pupil":
		centre -= Vector2(0, Replays.AIM_DOWN + Replays.EYES_UP)  # (their eyes)
	var listener := _listener(facts) if trope == "reaction" else ""
	var listener_at: Variant = null
	if listener != "":
		listener_at = _art_spot(listener, Vector2.ZERO) - Vector2(0, Replays.AIM_DOWN + Replays.FACE_UP)  # (the box close on their face)
	var beat_list := Replays.trope_beats(trope, frames, rec.fps, facts, centre, rec.size, listener_at)
	var sound := sound_of(rec.heard, stamps, rec.fps)
	mark_heard(beat_list, frames, stamps, rec.fps)
	var shown_name := _shown(who)
	var words := _trope_words(trope, who, facts, how)
	playing = ReplayScreen.new()
	playing.time_scale = scaled.call(1.0)
	playing.sting = sting
	playing.share = share
	var extra := {"box_name": _shown(listener), "timestamp": Replays.cctv_time(clock.call(), Time.get_date_string_from_system())}
	if words.has("line"):
		extra["line"] = words["line"]
	playing.setup(beat_list, rec.fps, shown_name, Replays.short_line(Censor.bleeped(str(facts.get("said", "")))), NightRules.clock_text(int(clock.call())), trope, extra)
	playing.set_meta("sound", sound)  # (what was heard, for its shared video)
	_keep_when_done(playing, how == "auto")
	host.add_child(playing)
	night.held = true
	_last_ms = Time.get_ticks_msec()
	sting.call(str(Replays.TROPES[trope]["sound"]))
	_count(how)
	if trope != "replay":
		_count(trope)
	event.call("replay", {"who": who, "how": how, "trope": trope, "triple": trope == "triple" or trope == "bite_triple", "mood": str(facts.get("mood", "")),
		"frames": frames.size(), "n": int(night.stats.replays.get(how, 0))})
	narrate.call(str(words["narration"]))
	DebugLog.say("Replay", "%s %s of %s: %d frames, %.1f s, centred at %d,%d%s" % [how, trope, who if who != "" else "the tent", frames.size(),
		Replays.length(beat_list, rec.fps), int(centre.x), int(centre.y), (", %s in the reaction box" % listener) if listener != "" else ""])
	var from := Time.get_ticks_msec()
	playing.finished.connect(_done.bind(from))
	if OS.get_cmdline_user_args().has("--replay-shots"):  # (to look at: the window halfway through, in logs/recorder/)
		_shoot(Replays.length(beat_list, rec.fps) * scaled.call(1.0) / 2.0, how)
	return true


## The night's closing: keeps its last few seconds of frames for the cookie (the recorder's about
## to stop and let them go), centred on the cat if she's about, or the owner, or the tent.
func keep_cookie() -> void:
	_cookie = {}
	var rec: Recorder = recorder.call()
	var frames: Array = rec.last(Replays.TROPE_SECONDS["cookie"]) if rec != null else []
	if frames.size() < Replays.MIN_FRAMES:
		DebugLog.say("Replay", "no cookie kept: %d frames held at closing" % frames.size())
		return
	var centre := Vector2(rec.size) / 2.0
	var on := "the tent"
	var spot: Variant = cat_at.call()
	if spot is Vector2:
		centre = Replays.to_art(spot, stage_at.call(), Recorder.PIXEL)
		on = "the cat"
	else:
		var owner_name := str(night.owner.get("name", ""))
		var at := _art_spot(owner_name, Vector2(-1, -1)) if owner_name != "" else Vector2(-1, -1)
		if at.x >= 0.0:
			centre = at
			on = "the owner"
	var stamps := rec.last_stamps(Replays.TROPE_SECONDS["cookie"])
	_cookie = {"frames": frames.duplicate(), "fps": rec.fps, "size": rec.size, "centre": centre, "on": on, "stamps": stamps, "sound": sound_of(rec.heard, stamps, rec.fps)}


## The cookie (쿠키 영상), at 3am after the NG reel (bar/outtakes.gd awaits it): the night's last
## seconds, kept at closing, wide and slow. True once it's played (or skipped); false if none was kept.
func play_cookie() -> bool:
	if _cookie.is_empty() or (playing != null and is_instance_valid(playing)) or not is_instance_valid(host):
		_count("cookie_none")
		DebugLog.say("Replay", "3am: no cookie (%s)" % ("nothing kept at closing" if _cookie.is_empty() else "the screen's busy"))
		return false
	var frames: Array = _cookie["frames"]
	var beat_list := Replays.trope_beats("cookie", frames, int(_cookie["fps"]), {}, _cookie["centre"], _cookie["size"])
	mark_heard(beat_list, frames, _cookie.get("stamps", PackedFloat64Array()), int(_cookie["fps"]))
	playing = ReplayScreen.new()
	playing.time_scale = scaled.call(1.0)
	playing.sting = sting
	playing.share = share
	playing.setup(beat_list, int(_cookie["fps"]), "", "", NightRules.clock_text(int(clock.call())), "cookie", {"line": ""})
	playing.set_meta("sound", _cookie.get("sound", {}))
	_keep_when_done(playing, true)
	host.add_child(playing)
	sting.call(str(Replays.TROPES["cookie"]["sound"]))
	_count("cookie")
	narrate.call("쿠키 영상: one last look, after the credits: %s, as the night ends." % _cookie["on"])
	DebugLog.say("Replay", "3am: the cookie, %d frames on %s, %.1f s" % [frames.size(), _cookie["on"], Replays.length(beat_list, int(_cookie["fps"]))])
	_cookie = {}
	var skipped: bool = await playing.finished
	playing = null
	if skipped:
		_count("cookie_skipped")
	return true


## What was heard while the frames were (stamps: their times; the recorder's sound recorder), for a
## shared video: {"samples": PackedVector2Array, "rate"}; {} if nothing was.
static func sound_of(heard: SoundRecorder, stamps: PackedFloat64Array, fps: int) -> Dictionary:
	if heard == null or heard.chunks.is_empty() or stamps.is_empty():
		return {}
	return {"samples": heard.span(stamps[0], stamps[-1] + 1.0 / maxi(fps, 1)), "rate": int(heard.rate)}


## Each beat given the stretch of that sound its own frames were heard in ("heard": Vector2, from
## and to, seconds from the first frame), so a slowed beat, a rewind, a triple's each gets its own.
static func mark_heard(beat_list: Array, frames: Array, stamps: PackedFloat64Array, fps: int) -> void:
	if stamps.size() != frames.size() or frames.is_empty():
		return
	var at := {}
	for k in frames.size():
		at[(frames[k] as Object).get_instance_id()] = stamps[k] - stamps[0]
	for beat in beat_list:
		var lo := INF
		var hi := -INF
		for image in beat.get("frames", []):
			var t: Variant = at.get((image as Object).get_instance_id())
			if t != null:
				lo = minf(lo, float(t))
				hi = maxf(hi, float(t))
		if lo <= hi:
			beat["heard"] = Vector2(lo, hi + 1.0 / maxi(fps, 1))


## A moment played again from the Moments tab (bar/tonights_moments.gd): beats as kept, words
## {"who", "at", "trope", "line", "box_name"}, its Share ▸ (with_share). The night held while it
## plays, as the PD's replay; not kept again. False if one's playing already.
func watch(beat_list: Array, frames_per_second: int, words: Dictionary, with_share: Callable) -> bool:
	if (playing != null and is_instance_valid(playing)) or beat_list.is_empty() or not is_instance_valid(host):
		return false
	var trope := str(words.get("trope", "replay"))
	playing = ReplayScreen.new()
	playing.time_scale = scaled.call(1.0)
	playing.sting = sting
	playing.share = with_share
	playing.setup(beat_list, frames_per_second, str(words.get("who", "")), "", str(words.get("at", "")), trope, {"line": str(words.get("line", "")), "box_name": str(words.get("box_name", ""))})
	host.add_child(playing)
	night.held = true
	sting.call(str(Replays.TROPES.get(trope, Replays.TROPES["replay"])["sound"]))
	_count("watched")
	DebugLog.say("Replay", "watched again from Moments: %s of %s at %s" % [trope, words.get("who", ""), words.get("at", "")])
	playing.finished.connect(_done.bind(Time.get_ticks_msec()))
	return true


## A replay given its id, and kept for the Moments tab once it's played (or skipped).
func _keep_when_done(screen: ReplayScreen, by_itself: bool) -> void:
	screen.set_meta("moment", int(moment_id.call()))
	screen.finished.connect(func(_skipped: bool):
		if kept.is_valid():
			kept.call(screen.aired(), by_itself))


## Someone's spot in the frames' art pixels (their face: AIM_DOWN below their middle), or else if
## they're nowhere on stage.
func _art_spot(who: String, otherwise: Vector2) -> Vector2:
	var spot: Variant = aim.call(who) if who != "" else null
	if spot is Vector2:
		return Replays.to_art(spot, stage_at.call(), Recorder.PIXEL) + Vector2(0, Replays.AIM_DOWN)
	return otherwise


## A trope's words (played how: "auto", "desk", "crew"): the transcript's line ("narration"), and the line under it if not what they said ("line").
func _trope_words(trope: String, who: String, facts: Dictionary, how: String = "auto") -> Dictionary:
	var shown_name := _shown(who)
	var theirs := "the tent" if shown_name == "" else ("the owner's" if shown_name == "the owner" else shown_name + "'s")
	match trope:
		"first_bite":
			var dish := str(facts.get("dish", "food"))
			return {"narration": "첫 입: %s first bite of the %s, slowed right down." % [theirs, dish], "line": "%s · the first bite of the %s" % [shown_name.to_upper(), dish]}
		"bite_triple":
			return {"narration": "첫 입: %s first bite, three times over. 맛있다!" % theirs}
		"freeze":
			if facts.has("loser"):  # (the bill fight)
				return {"narration": "정지: the bill fight, frozen at kawi, bawi, bo.", "line": "And that's when %s and %s both grabbed for the bill…" % [Names.given_name(str(facts.get("name", ""))), Names.given_name(str(facts.get("friend", "")))]}
			return {"narration": "정지: %s moment, slowed and frozen." % theirs, "line": "And that's when %s said it…" % ("the owner" if shown_name == "the owner" else shown_name)}
		"reaction":
			return {"narration": "리액션: %s moment again, %s face in the corner." % [theirs, _shown(_listener(facts)) + "'s"]}
		"rewind":
			return {"narration": "방금 뭐라고?: %s line, rewound and played again." % theirs}
		"reveal":
			return {"narration": "공개: back from the break, %s moment, three times over." % theirs}
		"pupil":
			if not facts.has("said"):  # (the camera, noticed)
				return {"narration": "동공지진: %s eyes as they spot the camera." % theirs, "line": "%s · CAUGHT ON CAMERA" % shown_name.to_upper()}
			return {"narration": "동공지진: %s eyes, caught out." % theirs}
		"cctv":
			return {"narration": "관찰카메라: %s caught on CCTV, on the way to %s plate." % [str(facts.get("cat", "the cat")), theirs], "line": ""}
	return {"narration": "다시 보기: %s, played again%s." % ["the tent" if shown_name == "" else theirs + " moment",
		", three times over" if trope == "triple" else str({"desk": " (the PD's replay)", "crew": " (the crew's replay)"}.get(how, ""))]}


func _shoot(after: float, how: String) -> void:
	await host.get_tree().create_timer(after).timeout
	if playing == null or not is_instance_valid(host):
		return
	await RenderingServer.frame_post_draw
	var folder := "res://logs/recorder/" if OS.has_feature("editor") else "user://logs/recorder/"
	Recorder.make_folder(folder)
	var path := folder + "%s_replay_%s.png" % [Time.get_datetime_string_from_system().replace(":", "").replace("T", "_"), how]
	host.get_viewport().get_texture().get_image().save_png(path)
	DebugLog.say("Replay", "the window mid-replay: %s" % ProjectSettings.globalize_path(path))


func _done(skipped: bool, from: int) -> void:
	night.held = false
	playing = null
	_count("held_ms", Time.get_ticks_msec() - from)
	if skipped:
		_count("skipped")
	DebugLog.say("Replay", "done%s: the night carries on" % (" (skipped)" if skipped else ""))


## Each second (the camera board's timer): now and then the crew's PD calls one of the desk's
## tropes, whichever can go (the replay most). True if they did.
func tick() -> bool:
	var crew: Variant = autopilot.call()
	if crew == null or night.events == null or not crew.has_method("replay_due") or not crew.replay_due(clock.call()):
		return false
	var choices: Array = Replays.DESK_TROPES.filter(func(each): return desk_refusal(str(each), "crew") == "")
	if choices.is_empty():
		return false
	var picked: String = "replay" if choices.has("replay") and randf() < 0.5 else str(choices[randi() % choices.size()])
	return desk_press("crew", picked)
