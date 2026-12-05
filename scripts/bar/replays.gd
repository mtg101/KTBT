extends RefCounted
## The instant replays (다시 보기): a big moment played again on TV, slowed and close, from the
## recorder's frames (bar/recorder.gd), over the tent with the night held while it plays (the clock
## and the talk wait: night.held). By itself after a big moment's caption (a shock, or the biggest,
## as the triple replay), 3 at most a night; and when the PD presses ▶ 리플레이 on the desk (beside
## the soundboard: the last 4 seconds, on whoever the camera's on), then a minute's wait. The crew's
## PD in a batch presses it now and then (autopilot.gd replay_due). The rules are in
## rules/replays.gd, the screen ui/replay_screen.gd. Each one's an event ("replay": the minute line's
## small bump, the timeline), counted (night.stats.replays), logged and in the transcript. No frames
## (headless, as the tests run, or the night just opened): none, counted.

const Night = preload("res://scripts/bar/night.gd")
const Replays = preload("res://scripts/rules/replays.gd")
const ReplayScreen = preload("res://scripts/ui/replay_screen.gd")
const Recorder = preload("res://scripts/bar/recorder.gd")
const Captions = preload("res://scripts/rules/captions.gd")
const Names = preload("res://scripts/rules/names.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const HoverButton = preload("res://scripts/ui/hover_button.gd")
const Ktv = preload("res://scripts/ui/ktv_style.gd")
const DebugLog = preload("res://scripts/debug_log.gd")

const BUTTON := "▶ 리플레이"
const ABOUT := "리플레이 (ripeullei): replay. Plays the last 4 seconds again on TV, slowed and close on whoever the camera's following (or whoever spoke last), with the night held while it plays. Then a minute before the next."
const CREW_HAS_IT := "The crew are at the desk (Let the crew run it): stop them from the menu to call one yourself."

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
var button: HoverButton  # ▶ 리플레이 on the desk
var playing: ReplayScreen  # the replay on screen, or null
var _last_auto_at := -1.0
var _desk_ready_ms := 0


## A new night: none replayed yet.
func new_night() -> void:
	_last_auto_at = -1.0
	_desk_ready_ms = 0
	if playing != null and is_instance_valid(playing):
		playing.end(true)


func _count(what: String, by: int = 1) -> void:
	night.stats.replays[what] = int(night.stats.replays.get(what, 0)) + by


## The night's events' listener: a big moment gets its replay by itself (Replays.auto_refusal),
## once its caption's had its time (and the pose it set off is in the frames).
func on_event(kind: String, facts: Dictionary, _about: Variant, _spot: Vector2) -> void:
	if kind != "big_moment":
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
	play("auto", str(facts.get("who", "")), facts, Replays.AUTO_SECONDS)


## The desk's button pressed, by the PD ("pd") or the crew ("crew"): the last DESK_SECONDS on
## whoever the camera's on (or whoever spoke last). False if it can't go: the crew have the desk,
## it's still waiting, one's playing, or there are no frames.
func desk_press(by: String = "pd") -> bool:
	if by == "pd" and autopilot.call() != null:
		DebugLog.say("Replay", "the desk's replay not played: the crew have the desk")
		return false
	if Time.get_ticks_msec() < _desk_ready_ms:
		_count("waiting")
		return false
	var who: String = camera_who.call()
	if who == "" and not night.said.is_empty():
		who = str(night.said[-1].get("speaker", ""))
	var said := ""
	for i in range(night.said.size() - 1, -1, -1):
		if str(night.said[i].get("speaker", "")) == who:
			said = str(night.said[i].get("text", ""))
			break
	if not play("crew" if by == "crew" else "desk", who, {"who": who, "said": said}, Replays.DESK_SECONDS):
		return false
	_desk_ready_ms = Time.get_ticks_msec() + int(scaled.call(Replays.DESK_WAIT) * 1000.0)
	refresh()
	return true


## Plays a replay (how: "auto", "desk" or "crew") of the last seconds, on who, the night held
## until it's done. False (counted) if there aren't the frames, or one's playing already.
func play(how: String, who: String, facts: Dictionary, seconds: float) -> bool:
	if playing != null and is_instance_valid(playing):
		_count("busy")
		return false
	var rec: Recorder = recorder.call()
	var frames: Array = rec.last(seconds) if rec != null else []
	if frames.size() < Replays.MIN_FRAMES:
		_count("no_frames")
		DebugLog.say("Replay", "no %s replay of %s: %d frames held" % [how, who if who != "" else "the tent", frames.size()])
		return false
	var spot: Variant = aim.call(who) if who != "" else null
	var centre := Vector2(rec.size) / 2.0
	if spot is Vector2:
		centre = Replays.to_art(spot, stage_at.call(), Recorder.PIXEL) + Vector2(0, Replays.AIM_DOWN)
	var three := how == "auto" and Replays.triple(facts)
	var beat_list := Replays.beats(frames, rec.fps, facts, centre, rec.size, three)
	var is_owner := not night.owner.is_empty() and who == str(night.owner["name"])
	var shown_name := "the owner" if is_owner else (Names.given_name(who) if who != "" else "")
	playing = ReplayScreen.new()
	playing.time_scale = scaled.call(1.0)
	playing.setup(beat_list, rec.fps, shown_name, Replays.short_line(str(facts.get("said", ""))), NightRules.clock_text(int(clock.call())))
	host.add_child(playing)
	night.held = true
	sting.call("whoosh")
	_count(how)
	if three:
		_count("triple")
	event.call("replay", {"who": who, "how": how, "triple": three, "mood": str(facts.get("mood", "")), "frames": frames.size(), "n": int(night.stats.replays.get(how, 0))})
	narrate.call("다시 보기: %s, played again%s." % ["the tent" if shown_name == "" else ("the owner's moment" if is_owner else "%s's moment" % shown_name),
		", three times over" if three else (" (the PD's replay)" if how == "desk" else (" (the crew's replay)" if how == "crew" else ""))])
	DebugLog.say("Replay", "%s replay of %s: %d frames%s, %.1f s at %.1fx, centred at %d,%d" % [how, who if who != "" else "the tent", frames.size(),
		", the triple" if three else "", Replays.length(beat_list, rec.fps), Replays.SLOW, int(centre.x), int(centre.y)])
	var from := Time.get_ticks_msec()
	playing.finished.connect(_done.bind(from))
	if OS.get_cmdline_user_args().has("--replay-shots"):  # (to look at: the window halfway through, in logs/recorder/)
		_shoot(Replays.length(beat_list, rec.fps) * scaled.call(1.0) / 2.0, how)
	return true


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


## ▶ 리플레이 for the desk (beside the soundboard's heading): its hover, greyed while it waits
## (counting down) or the crew have the desk. A timer of its own keeps it up to date, and lets the
## crew's PD press it now and then.
func make_button() -> HoverButton:
	button = HoverButton.new()
	button.name = "PdReplay"
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	button.custom_minimum_size = Vector2(118, 0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for state in ["normal", "hover", "pressed", "disabled"]:  # (slim: no taller than the heading beside it)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("2a2848") if state != "hover" else Color("3a3760")
		style.border_color = Ktv.YELLOW if state != "disabled" else Color("4a4770")
		style.set_border_width_all(1)
		style.set_corner_radius_all(3)
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 0
		style.content_margin_bottom = 0
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Ktv.YELLOW)
	button.add_theme_color_override("font_hover_color", Ktv.YELLOW)
	button.add_theme_color_override("font_disabled_color", Ktv.MUTED)
	button.pressed.connect(desk_press)
	var timer := Timer.new()
	timer.wait_time = 1.0
	timer.autostart = true
	timer.timeout.connect(_tick)
	button.add_child(timer)
	refresh()
	return button


func _tick() -> void:
	var crew: Variant = autopilot.call()
	if crew != null and night.events != null and crew.has_method("replay_due") and crew.replay_due(clock.call()):
		desk_press("crew")
	refresh()


## The button as it is now.
func refresh() -> void:
	if button == null or not is_instance_valid(button):
		return
	var wait := maxi(0, ceili((_desk_ready_ms - Time.get_ticks_msec()) / 1000.0))
	var crew := autopilot.call() != null
	button.text = BUTTON if wait == 0 else "▶ %d:%02d" % [floori(wait / 60.0), wait % 60]
	button.disabled = wait > 0 or crew
	button.set_card({"title": "Replay", "subtitle": ABOUT.trim_prefix("리플레이 (ripeullei): replay. "), "stripe": "yellow",
		"note": ("Ready again in %d seconds." % wait if wait > 0 else "Click to play it.") + ("\n" + CREW_HAS_IT if crew else "")})
