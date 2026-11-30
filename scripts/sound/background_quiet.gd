extends RefCounted
## Quiet in the background (the Sound menu's tick box, on to start with): every sound muted
## while the game's window isn't the one in front (watching something else while the faces are
## made after closing, PLAN.md 29 Nov), and back as soon as it's clicked again. Game (the
## autoload) hears the window's focus and decides (Game.quiet_check); a batch of autoplay keeps
## everything muted anyway, so it's left alone then. Remembered with the rest of the sound
## settings (Ambience.settings_path: "sound", "background_quiet"). Logged ("Sound: ...") and
## counted for the night's stats (NightStats.sound["background"]: "times", "seconds").

const SECTION := "sound"
const KEY := "background_quiet"


## The tick box as it was left (on if it's never been set).
static func load_enabled() -> bool:
	var settings := ConfigFile.new()
	if settings.load(Ambience.settings_path) != OK:
		return true
	return bool(settings.get_value(SECTION, KEY, true))


## The tick box, remembered for next time (anything else in the settings kept).
static func save_enabled(on: bool) -> void:
	var settings := ConfigFile.new()
	settings.load(Ambience.settings_path)
	settings.set_value(SECTION, KEY, on)
	settings.save(Ambience.settings_path)


## Whether the window's in front at launch, as the window itself says: it can start behind another
## (opened while something else is in front), and then no focus-out ever comes (PLAN.md 29 Nov:
## the tune played till it was clicked in and out). Headless (the tests, a batch) counts as in front.
static func in_front_now(display_name: String, focused: bool) -> bool:
	return display_name == "headless" or focused


## Whether the game should be quiet now: the tick box on, the window behind another, and not a
## batch of autoplay (which mutes everything itself, and is left to).
static func wanted(enabled: bool, in_front: bool, batch: bool) -> bool:
	return enabled and not in_front and not batch
