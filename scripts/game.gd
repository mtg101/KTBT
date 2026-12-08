extends Node
## The running game: which bar is open, and keeping it saved. Loaded at startup as the
## "Game" autoload (Project Settings → Globals), so every scene can reach it.
##
## Saving is automatic: the visit scene saves after creating a bar and after every visit,
## and this saves again when the window closes or you go back to the title screen, so
## there's never a "your progress will be lost" prompt. A visit that's still going when
## you quit simply ends; the bar carries on with the next customer.

const SaveStore = preload("res://scripts/save/save_store.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const Autoplay = preload("res://scripts/autoplay.gd")
const Ai = preload("res://scripts/ai/ai.gd")
const AiSettings = preload("res://scripts/ai/ai_settings.gd")
const BackgroundQuiet = preload("res://scripts/sound/background_quiet.gd")
const ErrorNotes = preload("res://scripts/error_notes.gd")
const Watchdog = preload("res://scripts/watchdog.gd")
const Hooks = preload("res://scripts/test_hooks.gd")
const Settings = preload("res://scripts/settings.gd")
const Stills = preload("res://scripts/stills.gd")
const Hovers = preload("res://scripts/ui/hovers.gd")

const TITLE_SCENE := "res://scenes/title.tscn"
const VISIT_SCENE := "res://scenes/visit.tscn"

## The open bar (see save_store.gd for what's in it). Empty means "a new bar, not invented yet":
## the visit scene invents its owner and name, then sets this and saves.
var bar := {}

## Test hooks. Tests can't let the game switch scenes (it would replace the test runner),
## so with change_scenes off, the scene the game asked for is just recorded.
var change_scenes := true
var requested_scene := ""

## The music, which carries on from scene to scene (see music.gd).
var music: Music = null

## A batch of nights playing themselves (`-- --autoplay=10`: see autoplay.gd), or null.
var stills: Stills = null  # stills of the window for Claude to look at (-- --stills), or null
var autoplay: Autoplay = null

## The production meeting's choices for a new bar being made again (the PD recast the owner:
## remake_bar), taken by the next bar the tent makes (visit.gd _invent_owner). {} otherwise.
var pending_setup := {}

## The title screen's warm-up of the AI's model (warm_up_ai), for the next night's stats (the
## bar takes it when its loading screen's done, and clears it): {"ok", "seconds", "why"}, with
## "going": true while it's still loading. {} if there's been none since.
var warmed := {}
var _warming: Ai = null

## Godot's errors, always: each in the night's notes, counted for its stats (error_notes.gd).
var error_notes := ErrorNotes.new()
## The freeze watchdog, on its own thread (watchdog.gd): beat() every frame.
var watchdog := Watchdog.new()
## Tonight's saves, for its stats (NightStats.ran["saves"]: the bar hands its own in each night):
## "ok", "failed", "longest_ms".
var save_counts := {}

## Quiet in the background (sound/background_quiet.gd): the Sound menu's tick box, whether the
## window's the one in front, whether it's muted for it now, and the count the bar hands
## tonight's stats ({"times": muted, "seconds": how long}: NightStats.sound["background"]).
var quiet_in_background := true
var in_front := true
var quiet_now := false
var quiet_counts := {}
var _quiet_since := 0
var _window_said := -1  # (what the window last said about being in front, 1 or 0: logged when it changes)
var _focus_seen := -1  # (the last focus signal, 1 in or 0 out, kept from before setup too: -1 for none yet)
var _launch_unsure := false  # (quiet from a launch with no focus signal, and nothing since: BackgroundQuiet.late_focus_out)


func _ready() -> void:
	DebugLog.from_args(OS.get_cmdline_user_args())  # (-- --log-all: every note on the console too)
	if not running_tests():  # (the notes from launch: logs/debug/<when>_launch.txt, till a night's file opens)
		var launch := DebugLog.start_launch()
		DebugLog.say("Debug log", "notes from launch in %s" % (ProjectSettings.globalize_path(launch) if launch != "" else "nowhere: couldn't write the launch file"))
	DebugLog.say("Launch", launch_note(OS.get_name(), Hooks.display_name if Hooks.display_name != "" else DisplayServer.get_name(), OS.get_cmdline_user_args()))
	if starts_minimized(OS.get_cmdline_user_args(), DisplayServer.get_name()):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
		Engine.max_fps = 60  # (nothing's drawn while it's minimized, so no screen to pace the loop)
		DebugLog.say("Launch", "minimized (--minimized): out of the way, but nothing's drawn, so no snapshots or recorder frames")
	if Stills.every_from(OS.get_cmdline_user_args()) > 0.0:  # (-- --stills: the window as it's drawn, every so often, for Claude)
		stills = Stills.new()
		stills.scale = 1.0 if Stills.full_from(OS.get_cmdline_user_args()) else Stills.SCALE
		if stills.begin(Stills.every_from(OS.get_cmdline_user_args()), starts_minimized(OS.get_cmdline_user_args(), DisplayServer.get_name())):
			add_child(stills)
		else:
			stills.free()
			stills = null
	var hovers := Hovers.new()  # every hover drawn as a card (Godot's plain tooltip is off: project.godot)
	hovers.name = "Hovers"
	add_child(hovers)
	OS.add_logger(error_notes)
	watchdog.start()
	quiet_in_background = BackgroundQuiet.load_enabled()
	Settings.listen(_setting_changed)  # (Quiet in the background, changed from any screen's Options)
	get_tree().root.focus_entered.connect(_window_focus_note.bind(true))  # (the window's own focus signals, only noted beside the app's)
	get_tree().root.focus_exited.connect(_window_focus_note.bind(false))
	DebugLog.say("Settings", "at launch, from %s: %s" % [ProjectSettings.globalize_path(Settings.path), Settings.summary()])
	autoplay = Autoplay.from_args(OS.get_cmdline_user_args())
	if autoplay != null:
		OS.add_logger(autoplay.errors)  # (the batch counts the errors, for its summary)
		AudioServer.set_bus_mute(0, true)  # (nobody's listening)
		AiSettings.override.merge(autoplay.settings_override(), true)  # (--faces, --ai: for this run only, the settings file untouched)
		DebugLog.say("Autoplay", "%d nights%s%s." % [autoplay.nights, (" (%s)" % autoplay.options_text()) if autoplay.options_text() != "" else "",
			(": %s" % autoplay.why) if autoplay.why != "" else ""])
		autoplay.write_running()  # (so the phone helper can see it's going)
	elif Autoplay.args_problem(OS.get_cmdline_user_args()) != "":  # (a batch asked for with a bad --hours, --faces or --ai: not started, and nothing left open)
		DebugLog.say("Autoplay", "Quitting: %s" % Autoplay.args_problem(OS.get_cmdline_user_args()))
		get_tree().quit.call_deferred(1)
		return
	_front_at_launch()


## Whether this run is the tests (GdUnit's command line tool): no launch file then.
static func running_tests() -> bool:
	for arg in OS.get_cmdline_args():
		if arg.ends_with("GdUnitCmdTool.gd"):
			return true
	return false


## The launch's first note: "KTBT started on Windows (display Windows), Godot 4.7.2; arguments: --autoplay=3".
## Whether to start minimized, out of the way (-- --minimized: a batch on the PC while it's in use).
## Godot draws nothing while it's minimized, so not for a run that needs the picture. Headless: no window.
static func starts_minimized(user_args: PackedStringArray, display: String) -> bool:
	return user_args.has("--minimized") and display != "headless"


static func launch_note(os_name: String, display: String, user_args: PackedStringArray) -> String:
	return "KTBT started on %s (display %s), Godot %s; arguments: %s" % [os_name, display,
		Engine.get_version_info().get("string", "?"), " ".join(user_args) if not user_args.is_empty() else "none"]


## The crew run it (the menu: autoplay started in the game) for so many nights, on the open bar.
## Not on the phone helper's list (no running file: its Stop ends the game's process, and this
## is someone's game, not a test batch). Null if a batch is going already.
func start_autoplay(how_many: int) -> Autoplay:
	if autoplay != null or bar.is_empty():
		return null
	autoplay = Autoplay.in_game(how_many, str(bar.get("id", "")))
	OS.add_logger(autoplay.errors)
	DebugLog.say("Autoplay", "%d nights, the crew running it (from the menu)." % autoplay.nights)
	return autoplay


## The batch is over and the bar's the player's again (started in the game, or stopped by hand).
func end_autoplay() -> void:
	if autoplay == null:
		return
	OS.remove_logger(autoplay.errors)
	if autoplay.from_command_line:
		Autoplay.clear_running()
		AudioServer.set_bus_mute(0, false)  # (someone's here now)
	autoplay = null


## Warms the AI's model up as the title screen opens, so the bar's first reply doesn't wait up to
## a minute for Ollama to load it (it unloads after 30 idle minutes). Here rather than on the
## title, so it carries on when the title gives way to the bar. Not if the AI's offline, or a
## warm-up's going already. Noted, and counted in the next night's stats ("Opening:").
func warm_up_ai() -> void:
	if _warming != null:
		return
	_warming = Ai.new()
	_warming.name = "WarmUp"
	add_child(_warming)
	var started := Time.get_ticks_msec()
	warmed = {"going": true, "ok": false, "seconds": 0.0, "why": ""}
	var done: Dictionary = await _warming.warm_up()
	var why_offline := _warming.offline_reason
	_warming.queue_free()
	_warming = null
	if done.is_empty():
		warmed = {}
		DebugLog.say("AI", "not warming the model up at the title: offline (%s)" % (why_offline if why_offline != "" else "no Ollama"))
		return
	warmed = done
	if bool(done["ok"]):
		DebugLog.say("AI", "warmed the model up at the title: loaded in %.1fs" % float(done["seconds"]))
	else:
		DebugLog.say("AI", "warming the model up at the title failed after %.1fs: %s" % [(Time.get_ticks_msec() - started) / 1000.0, done["why"]])


## Starts the music if it isn't going yet (the title screen and the bar both ask).
func start_music() -> Music:
	if music == null:
		music = Music.new()
		music.name = "Music"
		add_child(music)
	return music


## Start a brand new bar.
func new_bar() -> void:
	bar = {}
	DebugLog.bar_opening()
	DebugLog.say("Title", "a new bar")
	_go(VISIT_SCENE)


## A new bar made again, with the production meeting's choices (the PD changed the owner's kind
## after they'd been made: visit.gd _recast_owner): the half-made bar's save goes, and the tent
## goes up again, the meeting reopened with setup.
func remake_bar(setup: Dictionary) -> void:
	if str(bar.get("id", "")) != "" and int(bar.get("nights", 0)) == 0:
		SaveStore.delete_bar(str(bar["id"]))
	bar = {}
	pending_setup = setup.duplicate(true)
	DebugLog.say("Title", "a new bar, made again: the PD recast the owner")
	_go(VISIT_SCENE)


## Open a saved bar. Returns false if it couldn't be loaded.
func open_bar(id: String) -> bool:
	var loaded := SaveStore.load_bar(id)
	if loaded.is_empty():
		return false
	bar = loaded
	if autoplay == null and bool(bar.get("autoplay", false)):  # (opened by hand: the player's now, 3 Dec)
		bar.erase("autoplay")
		SaveStore.save_bar(bar)
		DebugLog.say("Title", "%s was played by autoplay; opened by hand, it's the player's now (no longer marked)" % str(bar.get("name", "?")))
	DebugLog.bar_opening()
	DebugLog.say("Title", "opening %s (%s), night %d next" % [str(bar.get("name", "?")), str(bar.get("id", "")), int(bar.get("nights", 0)) + 1])
	_go(VISIT_SCENE)
	return true


func _process(_delta: float) -> void:
	watchdog.beat()


func _exit_tree() -> void:
	watchdog.stop()
	OS.remove_logger(error_notes)


## Save the open bar, if there is one: noted (and how long it took), and counted for tonight.
func save() -> void:
	if not bar.is_empty():
		var started := Time.get_ticks_usec()
		var result := SaveStore.save_bar(bar)
		var ms := (Time.get_ticks_usec() - started) / 1000.0
		save_counts["longest_ms"] = maxi(int(save_counts.get("longest_ms", 0)), roundi(ms))
		if result != OK:
			save_counts["failed"] = int(save_counts.get("failed", 0)) + 1
			DebugLog.say("Save", "couldn't save %s: error %d (%s)" % [str(bar.get("id", "")), result, error_string(result)])
			push_error("Couldn't save the bar (error %d)." % result)
		else:
			save_counts["ok"] = int(save_counts.get("ok", 0)) + 1
			DebugLog.say("Save", "saved %s (%.0f ms)" % [str(bar.get("id", "")), ms])


## Save, close the bar and go back to the title screen.
func back_to_title() -> void:
	save()
	bar = {}
	Settings.counts = {}  # (tonight's stats are done with: a change at the title is only noted)
	if DebugLog.back_to_launch():
		DebugLog.say("Debug log", "back at the title: the notes go on in the launch file")
	_go(TITLE_SCENE)


## Save and quit the game (autoplay, at the end of its batch). Tests only record it.
func quit() -> void:
	save()
	if autoplay != null:
		Autoplay.clear_running()
	requested_scene = "quit"
	if change_scenes:
		get_tree().quit()


func _go(scene_path: String) -> void:
	requested_scene = scene_path
	if change_scenes:
		get_tree().change_scene_to_file(scene_path)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()
		if autoplay != null:
			autoplay.stop_by_hand("the window was closed")  # (its summary says so, and when)
			if not bar.is_empty():
				autoplay.save_summary(str(bar.get("name", "")), str(bar.get("id", "bar")))
			Autoplay.clear_running()  # (the batch closed by hand: not running any more)
			DebugLog.say("Autoplay", "the window was closed: the batch stops here")
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_focus_seen = 0
		if BackgroundQuiet.late_focus_out(_launch_unsure, in_front):  # (2 Dec: the first click on a window launched behind sends this)
			_set_front(true, "focus out, the first after a quiet launch: the window coming forward")
		else:
			_set_front(false, "focus out")
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focus_seen = 1
		_set_front(true, "focus in")


## A click or a key in the window: it's in front, whatever was thought (2 Dec: a click sent no
## focus-in, and the sound stayed off).
func _input(event: InputEvent) -> void:
	if not in_front and BackgroundQuiet.proves_in_front(event):
		_set_front(true, "a click or key in the window")


## What the window says about being in front (DisplayServer.window_is_focused; Hooks.window_front in
## the tests): only noted beside what the game thinks, never used to decide (2 Dec: it's a step
## behind, in front just after a focus-out and behind just after a focus-in).
func _window_in_front() -> bool:
	if Hooks.window_front >= 0:
		return Hooks.window_front == 1
	return DisplayServer.window_is_focused()


## Whether the window's in front, and why it's thought so: logged when it changes, with what the
## window itself says beside it (so a wrong answer from the window shows in the notes), then
## quiet_check.
func _set_front(front: bool, why: String) -> void:
	_launch_unsure = false  # (anything after launch settles it: only the launch itself sets it again)
	var says := _window_in_front()
	if front != in_front or int(says) != _window_said:
		DebugLog.say("Sound", BackgroundQuiet.front_note(front, why, says))
	in_front = front
	_window_said = int(says)
	quiet_check()


## At launch: in front if a focus-in has come already (even before this setup), behind with none
## yet (quiet till it's clicked or focused: it can open behind another window, and then no signal
## comes), headless (the tests, a batch) in front (BackgroundQuiet.at_launch). The tests count as
## headless whatever their display (BackgroundQuiet.launch_display: 2 Dec, GitHub's run has an X11
## one, and every test after launch was quiet).
func _front_at_launch() -> void:
	var display := BackgroundQuiet.launch_display(Hooks.display_name, running_tests(), DisplayServer.get_name())
	in_front = not BackgroundQuiet.at_launch(display, _focus_seen)  # (so the launch is always noted)
	_set_front(BackgroundQuiet.at_launch(display, _focus_seen), "at launch" if _focus_seen < 0 else "at launch, from the focus signal before it")
	_launch_unsure = not in_front and _focus_seen < 0


## The window's own focus signals (the root window's focus_entered and focus_exited), noted beside
## the app's to see which tells the truth after a launch behind another window (2 Dec); not used
## to decide.
func _window_focus_note(entered: bool) -> void:
	DebugLog.say("Sound", "the window's own focus %s (the game thinks %s)" % ["in" if entered else "out", "in front" if in_front else "behind"])


## The Sound menu's "Quiet in the background" tick box: remembered (noted and counted: settings.gd),
## and applied straight away (_setting_changed).
func set_quiet_in_background(on: bool) -> void:
	Settings.change(BackgroundQuiet.KEY, on)


## A setting changed (settings.gd), on any screen: Quiet in the background applied straight away.
func _setting_changed(key: String, value: Variant) -> void:
	if key != BackgroundQuiet.KEY:
		return
	var on := bool(value)
	quiet_in_background = on
	if on:
		_set_front(true, "the tick box was clicked")  # (it's in front to be clicked: 2 Dec, ticking it muted at once)
	else:
		quiet_check()


## Every sound muted while the window's behind another (the tick box on), back when it's in front
## again: logged and counted each time (quiet_counts).
func quiet_check() -> void:
	var batch := autoplay != null and autoplay.from_command_line
	var want := BackgroundQuiet.wanted(quiet_in_background, in_front, batch)
	if want == quiet_now:
		return
	quiet_now = want
	if want:
		_quiet_since = Time.get_ticks_msec()
		quiet_counts["times"] = int(quiet_counts.get("times", 0)) + 1
		DebugLog.say("Sound", "The window's in the background: every sound quiet until it's back")
	else:
		var seconds := (Time.get_ticks_msec() - _quiet_since) / 1000.0
		quiet_counts["seconds"] = float(quiet_counts.get("seconds", 0.0)) + seconds
		DebugLog.say("Sound", "The window's back in front: sound on again (quiet for %.0fs)" % seconds)
	if Ambience.make_sound:
		AudioServer.set_bus_mute(0, want)
