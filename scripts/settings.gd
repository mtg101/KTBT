extends RefCounted
## The game's settings, in one place: the Options (Screen: Bubbles, Captions, Reading pauses;
## Sound: the tent's sound, the Effects, the Voices, the Music and their sliders, the Voice speed, Quiet in the
## background) and
## the transcript's text size, kept in one file, `settings.cfg` in the user folder, for everyone
## on this PC (not per bar). The tests have their own file (Hooks.for_tests), fresh for each test.
##
## Each setting is "section/key" ("screen/bubbles"), with its first-launch default in DEFAULTS.
## change() saves it, notes it ("Settings: Bubbles off"), counts it (tonight's stats, while a bar's
## open: `counts`, which the bar points at them) and tells whoever's listening (the tent's sound,
## the music, Game's quiet in the background, the bar), so a change from any screen is picked up.

const DebugLog = preload("res://scripts/debug_log.gd")

## Where they're kept (the tests point it at their own file).
static var path := "user://settings.cfg"

## Each setting's default on a first launch.
const DEFAULTS := {
	"screen/bubbles": true, "screen/captions": true, "screen/reading_pauses": false,
	"sound/on": true, "sound/volume": 0.8, "effects/on": true, "effects/volume": 0.8,
	"music/on": true, "music/volume": 0.5, "sound/background_quiet": true,
	"voices/on": true, "voices/volume": 0.7, "voices/speed": 1.5,
}
## Their names in the notes and the stats.
const NAMES := {
	"screen/bubbles": "Bubbles", "screen/captions": "Captions", "screen/reading_pauses": "Reading pauses",
	"sound/on": "Sound", "sound/volume": "Sound volume", "effects/on": "Effects", "effects/volume": "Effects volume",
	"music/on": "Music", "music/volume": "Music volume", "sound/background_quiet": "Quiet in the background",
	"voices/on": "Voices", "voices/volume": "Voices volume", "voices/speed": "Voice speed",
}

## Where each change is counted: setting's name -> times. The bar points it at tonight's stats
## (NightStats.settings) as a night opens, and Game back at a fresh one at the title.
static var counts := {}
## Who hears each change: Callables taking (key, value). Listened to as a node's made, and let go
## as it goes (Ambience, Music, the bar; Game for as long as the game runs).
static var _listeners: Array = []


## A setting as it was left, or its first-launch default (`otherwise` for one not in DEFAULTS:
## the transcript's text size).
static func read(key: String, otherwise: Variant = null) -> Variant:
	var fallback: Variant = DEFAULTS.get(key, otherwise)
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return fallback
	return file.get_value(key.get_slice("/", 0), key.get_slice("/", 1), fallback)


## A tick box's setting.
static func flag(key: String) -> bool:
	return bool(read(key))


## A slider's setting, 0 to 1.
static func level(key: String) -> float:
	return clampf(float(read(key)), 0.0, 1.0)


## Kept for next time, and nothing else (anything else in the file kept too).
static func save(key: String, value: Variant) -> void:
	var file := ConfigFile.new()
	file.load(path)  # (keep the rest)
	file.set_value(key.get_slice("/", 0), key.get_slice("/", 1), value)
	file.save(path)


## A setting changed: kept, told to whoever's listening, and (noted: true) noted and counted. A
## slider being dragged passes noted false, then note() once it's let go.
static func change(key: String, value: Variant, noted := true) -> void:
	save(key, value)
	if noted:
		note(key, value)
	for listener in _listeners.duplicate():
		if (listener as Callable).is_valid():
			(listener as Callable).call(key, value)
		else:
			_listeners.erase(listener)


## Noted ("Settings: Sound volume 30%") and counted.
static func note(key: String, value: Variant) -> void:
	var setting_name := str(NAMES.get(key, key))
	counts[setting_name] = int(counts.get(setting_name, 0)) + 1
	DebugLog.say("Settings", "%s %s" % [setting_name, value_text(value, key)])


## How a value reads in a note: on, off, 30%; a speed 1.5x.
static func value_text(value: Variant, key := "") -> String:
	if key == "voices/speed":
		return "%sx" % String.num(float(value), 2)
	if value is bool:
		return "on" if value else "off"
	if value is float:
		return "%d%%" % roundi(float(value) * 100.0)
	return str(value)


## Every setting as it is, in a line for the launch's notes: "Bubbles on · Captions on · …".
static func summary() -> String:
	var parts: Array = []
	for key in DEFAULTS:
		parts.append("%s %s" % [NAMES[key], value_text(read(key), key)])
	return " · ".join(PackedStringArray(parts))


## Hear every change from now on (key, value), until unlisten.
static func listen(listener: Callable) -> void:
	if not _listeners.has(listener):
		_listeners.append(listener)


static func unlisten(listener: Callable) -> void:
	_listeners.erase(listener)
