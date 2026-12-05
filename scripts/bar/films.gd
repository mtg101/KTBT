extends RefCounted
## The videos (Stage 4 of the instant replays: docs/mockups/videos.html): the night's films, cut
## from the recorder's frames (bar/recorder.gd) as each line's said (a second before it, a second
## after, close on the speaker) and as each post's snapshot's taken, held while the night goes on
## (the last Films.MOST_LINES lines', and any pinned, whatever their age), and at 3am kept with
## the bar for what the show uses (keep: a strip beside its save, rules/films.gd). ui/film_view.gd
## plays them. Counted (night.stats.films), logged.

const Night = preload("res://scripts/bar/night.gd")
const Films = preload("res://scripts/rules/films.gd")
const Replays = preload("res://scripts/rules/replays.gd")
const Recorder = preload("res://scripts/bar/recorder.gd")
const SaveStore = preload("res://scripts/save/save_store.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

var night: Night
var host: Node  # for the timers
var recorder: Callable  # () -> Recorder: tonight's
var aim: Callable  # (who) -> Vector2 on the window, or null (gone)
var stage_at: Callable  # () -> Vector2: the stage's top left on the window
var scaled: Callable = func(seconds: float) -> float: return seconds  # the tent's time scale (tests)
var bar_id: Callable = func() -> String: return ""  # () -> the bar's id (where films are kept)
var held := {}  # key (Films.key, or "snap:" + a snapshot's) -> {"who", "frames", "fps"}
var _order: Array = []  # the keys held, oldest first
var _pinned := {}  # keys held whatever their age


## A new night: nothing held.
func new_night() -> void:
	held = {}
	_order = []
	_pinned = {}


func _count(what: String, by: int = 1) -> void:
	night.stats.films[what] = int(night.stats.films.get(what, 0)) + by


## A line's been said: its film, cut a moment later (the second after it too). On the timer's
## signal, not an await: a night closed meanwhile (the part let go) never hears it.
func line_said(speaker: String, text: String) -> void:
	if speaker == "" or text.strip_edges() == "" or not _ticking():
		return
	host.get_tree().create_timer(scaled.call(Films.AFTER)).timeout.connect(_cut_line.bind(speaker, text))


func _cut_line(speaker: String, text: String) -> void:
	if _ticking():
		cut(Films.key(speaker, text), speaker)


## A snapshot's being taken for a post (key: its snap key; aim: () -> its spot on the window, as
## the snapshot's): the seconds up to it, at the same spot, after the same wait.
func snapshot(key: String, who: String, aim_at: Callable, delay: float = 0.0) -> void:
	if held.has("snap:" + key) or not _ticking():
		return
	if delay <= 0.0:
		_cut_snap(key, who, aim_at)
		return
	host.get_tree().create_timer(delay).timeout.connect(_cut_snap.bind(key, who, aim_at))


func _cut_snap(key: String, who: String, aim_at: Callable) -> void:
	if _ticking():
		cut("snap:" + key, who, aim_at.call())


## Whether the tent's still there to cut from.
func _ticking() -> bool:
	return host != null and is_instance_valid(host) and host.is_inside_tree()


## Cuts a film now from the recorder's last seconds, held under key: on point (on the window) if
## given, else on who. False (counted) if there aren't the frames.
func cut(key: String, who: String, point: Variant = null) -> bool:
	var rec: Recorder = recorder.call()
	var spot: Variant = point if point is Vector2 else (aim.call(who) if who != "" else null)
	var frames: Array = []
	if rec != null:
		var centre := Vector2(rec.size) / 2.0
		if spot is Vector2:
			centre = Replays.to_art(spot, stage_at.call(), Recorder.PIXEL) + Vector2(0, Replays.AIM_DOWN if not point is Vector2 else 0.0)
		frames = Films.cut(rec.last(Films.SECONDS + 0.05), rec.fps, centre, rec.size)
	if frames.is_empty():
		_count("no_frames")
		return false
	held[key] = {"who": who, "frames": frames, "fps": Films.fps_of(rec.fps)}
	_order.erase(key)
	_order.append(key)
	_count("cut")
	_trim()
	return true


## A line pinned (kept whatever its age), or let go of (pinned false).
func pin(speaker: String, text: String, pinned: bool = true) -> void:
	if pinned:
		_pinned[Films.key(speaker, text)] = true
	else:
		_pinned.erase(Films.key(speaker, text))


## The film held for a line ({} if none).
func film(speaker: String, text: String) -> Dictionary:
	return held.get(Films.key(speaker, text), {})


## Keeps a held film with the bar (key: Films.key or "snap:..."), as a strip named stub.png
## beside its save: {"file", "frames", "fps", "who"}, or {} (none held, or not saved: counted).
func keep(key: String, stub: String) -> Dictionary:
	var one: Dictionary = held.get(key, {})
	if one.is_empty():
		return {}
	var file := stub + ".png"
	if SaveStore.save_picture(str(bar_id.call()), file, Films.strip(one["frames"])) != OK:
		_count("kept_failed")
		DebugLog.say("Films", "couldn't keep the film %s (as %s)" % [key, file])
		return {}
	_count("kept")
	DebugLog.say("Films", "kept %s's film (%d frames) as %s" % [one["who"], (one["frames"] as Array).size(), file])
	return {"file": file, "frames": (one["frames"] as Array).size(), "fps": int(one["fps"]), "who": str(one["who"])}


func _trim() -> void:
	var lines := _order.filter(func(k): return not _pinned.has(k) and not str(k).begins_with("snap:"))  # (a post's, and a pinned line's, kept till 3am)
	while lines.size() > Films.MOST_LINES:
		var oldest: String = lines.pop_front()
		_order.erase(oldest)
		held.erase(oldest)
		_count("let_go")
