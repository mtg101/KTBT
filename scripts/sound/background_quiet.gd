extends RefCounted
## Quiet in the background (the Sound menu's tick box, on to start with): every sound muted
## while the game's window isn't the one in front (watching something else while the faces are
## made after closing, PLAN.md 29 Nov), and back as soon as it's clicked again. Game (the
## autoload) hears the window's focus and decides (Game.quiet_check); a batch of autoplay keeps
## everything muted anyway, so it's left alone then. Remembered with the rest of the sound
## settings (settings.gd: "sound/background_quiet"). Logged ("Sound: ...") and
## counted for the night's stats (NightStats.sound["background"]: "times", "seconds").

const Settings = preload("res://scripts/settings.gd")
const KEY := "sound/background_quiet"


## The tick box as it was left (on if it's never been set).
static func load_enabled() -> bool:
	return Settings.flag(KEY)


## Whether the window's in front at launch: as the last focus signal said (1 in, 0 out; it can come
## before Game's set up), and behind with none yet, quiet till it's clicked or focused (it can open
## behind another window, and then no signal comes: PLAN.md 29 Nov). Never what the window says
## (DisplayServer.window_is_focused is a step behind: 2 Dec). Headless (the tests, a batch) counts
## as in front.
static func at_launch(display_name: String, focus_seen: int) -> bool:
	return display_name == "headless" or focus_seen == 1


## The display at launch, for at_launch: a test's own (Hooks.display_name) if it set one, headless
## for any other test run (GitHub's runs the tests with an X11 display, where no focus signal comes:
## 2 Dec, quiet from launch failed the run), and the real one otherwise.
static func launch_display(hooked: String, tests: bool, real: String) -> String:
	if hooked != "":
		return hooked
	return "headless" if tests else real


## Whether a focus-out means the window's coming forward: the first signal after a launch that was
## quiet for want of one (unsure), while still thought behind. Windows gives the window focus for a
## moment as it opens, before Game's listening, so its focus-in is never heard, and the first click
## that brings it forward sends that focus-out, late (user, 2 Dec: the first click left it quiet,
## and only clicking away and back brought the sound; every launch file starts "Behind (focus out);
## the window says in front").
static func late_focus_out(unsure: bool, in_front: bool) -> bool:
	return unsure and not in_front


## Whether the game should be quiet now: the tick box on, the window behind another, and not a
## batch of autoplay (which mutes everything itself, and is left to).
static func wanted(enabled: bool, in_front: bool, batch: bool) -> bool:
	return enabled and not in_front and not batch


## Whether an input event proves the window's in front: a click or a key pressed in it (moving the
## mouse over a window behind another doesn't).
static func proves_in_front(event: InputEvent) -> bool:
	return (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed()


## The note when the game's mind or the window's answer changes: "Sound: in front (a click or key
## in the window); the window says behind".
static func front_note(front: bool, why: String, window_says: bool) -> String:
	return "%s (%s); the window says %s" % ["In front" if front else "Behind", why, "in front" if window_says else "behind"]
