class_name Ambience
extends Node
## The tent's background sound. For now every sound is made in code (placeholders until
## real recordings): a loop for each layer (the city's hum, drizzle, rain, wind, the odeng
## pot, sizzling, the murmur at the counter, cicadas), faded up and down to match the scene,
## and one-off sounds for what happens (cars and trucks on the overpass, a delivery scooter,
## the subway, glasses, a pour, stools, the cash tin, the cat). The game says what's going
## on (set_scene, play); this only decides how it sounds.

const Captions = preload("res://scripts/rules/captions.gd")
const Cues = preload("res://scripts/sound/cues.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const KitSounds = preload("res://scripts/sound/kit_sounds.gd")
const NightRules = preload("res://scripts/rules/night_rules.gd")
const OpeningSounds = preload("res://scripts/sound/opening_sounds.gd")
const CardSounds = preload("res://scripts/sound/card_sounds.gd")
const NightSounds = preload("res://scripts/sound/night_sounds.gd")
const TvSounds = preload("res://scripts/sound/tv_sounds.gd")
const Synth = preload("res://scripts/sound/synth.gd")
const SoundFiles = preload("res://scripts/sound/sound_files.gd")

## Test hooks: false makes no sound at all (nothing is made or played); and where the
## Sound on/off setting is kept.
static var make_sound := true
static var settings_path := "user://settings.cfg"

const RATE := 22050
const LOOP_SECONDS := 6.0
const CROSSFADE_SECONDS := 0.3
const BUS := "Ambience"
const EFFECTS_BUS := "Effects"  # the TV's stings, the reactions and the desk's clicks (the Effects slider)
## Each loop's loudness when fully up, and each one-off's (dB).
const LOOPS := {"hum": -20.0, "drizzle": -16.0, "rain": -11.0, "wind": -17.0, "simmer": -32.0,
	"sizzle": -21.0, "murmur": -23.0, "cicadas": -27.0, "runoff": -21.0, "hush": -27.0}
const SOUNDS := {"car": -17.0, "truck": -15.0, "scooter": -19.0, "subway": -19.0, "clink": -15.0,
	"pour": -22.0, "scrape": -19.0, "cash": -17.0, "meow": -17.0}
## The Effects sounds (the TV captions' stings, Captions.CAPTION_STINGS; the reactions'; the
## desk's click), louder than the scene, never muffled; how they're mixed is SoundCues.MIX.
const STINGS := {"siren": -16.0, "whoosh": -14.0, "ding": -12.0, "sparkle": -14.0, "nyang": -11.0, "pop": -12.0,
	"dun": -10.0, "sad": -13.0, "boing": -12.0, "thunder": -8.0, "click": -20.0,
	"theme": -11.0, "bumper": -11.0, "card_slap": -15.0,
	# The TV pops (TvSounds): the captions' own stings, and the reactions'.
	"tv_bustle": -14.0, "tv_cricket": -14.0, "tv_bell": -13.0, "tv_curious": -13.0, "tv_shutter_down": -14.0,
	"tv_piano": -13.0, "tv_heartbeat": -12.0, "tv_tiptoe": -14.0, "tv_kaching": -13.0, "tv_levelup": -15.0,
	"tv_mic": -15.0, "tv_fanfare": -13.0, "tv_handbell": -14.0, "tv_fanfare_big": -12.0, "tv_munch": -13.0,
	"tv_coins": -14.0, "tv_claps": -13.0, "tv_owl": -13.0, "tv_lonely": -13.0, "tv_cheers": -14.0,
	"tv_cap": -13.0, "tv_slaps": -13.0, "tv_titanic": -13.0, "tv_tick": -14.0,
	"tv_dugeun": -11.0, "tv_harp": -12.0, "tv_caw": -12.0, "tv_thwack": -11.0,
	"tv_trombone": -14.0,
	# The screens' sounds (TvSounds, SoundCues.SCREENS).
	"screen_rung_up": -11.0, "screen_drumroll": -14.0, "screen_reveal": -9.0, "screen_bump": -20.0, "screen_peak": -15.0,
	"screen_page": -16.0, "screen_stamp": -12.0, "screen_shutter": -15.0, "screen_post": -18.0, "screen_comment": -22.0,
	"screen_tape": -15.0, "screen_clock": -17.0, "screen_pin": -15.0, "screen_refused": -18.0}  # (the desk's card slapped down: CardSounds)  # (the show's theme and its bumper: OpeningSounds)
const FADE_PER_SECOND := 0.5  # how fast a loop moves to its new level
const LAST_TRAIN := 24 * 60 + 60  # no subway rumbling under the street after 1am

static var current: Ambience = null  # the one in the tent now (so a screen can play its sound: screen)
static var _made: Dictionary = {}  # name -> AudioStreamWAV, made once per run

var enabled := true  # the Sound toggle
var volume := 0.8  # the Sound volume slider, 0 to 1
var effects_enabled := true  # the Effects toggle
var effects_volume := 0.8  # the Effects slider, 0 to 1
## Where tonight's cues are counted (the night's stats' `sound`): {"played": {sound: n},
## "muted", "delayed", "cut", "ducked", "dropped": {why: n}}. Set by the bar.
var counts: Dictionary = {}
var last_dropped := false  # the last cue was dropped (unknown, or the mix said no): the soundboard reads it
## Opening the bar in sound (open_up): {"scene": "a new bar" | "reopening", "played", "captions", "stopped"}; {} if not.
var opening: Dictionary = {}
## The power card: the lights out, and with them the tent's electric loops (DARK_LOOPS).
var power_out := false
const DARK_LOOPS := ["hum", "sizzle"]
var _opening_run := 0
var ringing := ""  # whose phone's ringing (the phone card), "" for none
var _phone_call := 0  # (a new call, or an answer, stops the last one's rings)
var _playing: Array = []  # the Effects sounds still sounding: {"sound", "rank", "at", "until", "player"}
var _last_at: Dictionary = {}  # each Effects sound's last start (real seconds)
var _duck_until := -INF  # the tent and music are down until then (real seconds)...
var _duck_depth := 0.0  # ...by this much (dB)
var _built := false
var _loops: Dictionary = {}  # layer -> AudioStreamPlayer
var _level: Dictionary = {}  # layer -> how far up it is now (0 to 1)
var _target: Dictionary = {}  # layer -> how far up it should be
var _busy := 0.5  # how busy the street is (0 to 1)
var _minutes := 18 * 60
var _next := {"car": 3.0, "scooter": 20.0, "subway": 40.0, "tarp_flap": 25.0, "passersby": 30.0}  # real seconds until each comes by
var _weather := ""  # tonight's (a NightRules.weather_kind): the umbrellas, the tarp's flap
var _open := false  # the night's running (the passers-by)


func _ready() -> void:
	enabled = load_enabled()
	volume = load_volume()
	effects_enabled = bool(_setting("effects", "on", true))
	effects_volume = clampf(float(_setting("effects", "volume", 0.8)), 0.0, 1.0)
	if not make_sound:
		return
	AudioServer.set_bus_mute(_bus(), not enabled)
	AudioServer.set_bus_volume_db(_bus(), linear_to_db(maxf(volume, 0.001)))
	_apply_effects()
	_build()


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null
	if make_sound:
		AudioServer.set_bus_volume_db(Cues.under_bus(), 0.0)  # (never left ducked)


## The Effects toggle: on or off, remembered for next time.
func set_effects_enabled(on: bool) -> void:
	effects_enabled = on
	_apply_effects()
	_remember("effects", "on", on)
	DebugLog.say("Sound", "Effects %s" % ("on" if on else "off"))


## The Effects slider (0 to 1), remembered for next time.
func set_effects_volume(level: float) -> void:
	effects_volume = clampf(level, 0.0, 1.0)
	_apply_effects()
	_remember("effects", "volume", effects_volume)


static func load_effects_enabled() -> bool:
	return bool(_setting("effects", "on", true))


static func load_effects_volume() -> float:
	return clampf(float(_setting("effects", "volume", 0.8)), 0.0, 1.0)


static func _setting(section: String, key: String, otherwise: Variant) -> Variant:
	var settings := ConfigFile.new()
	if settings.load(settings_path) != OK:
		return otherwise
	return settings.get_value(section, key, otherwise)


static func _remember(section: String, key: String, value: Variant) -> void:
	var settings := ConfigFile.new()
	settings.load(settings_path)  # keep anything else in there
	settings.set_value(section, key, value)
	settings.save(settings_path)


func _apply_effects() -> void:
	if not make_sound:
		return
	AudioServer.set_bus_mute(_effects_bus(), not effects_enabled or effects_volume <= 0.0)
	AudioServer.set_bus_volume_db(_effects_bus(), linear_to_db(maxf(effects_volume, 0.001)))


## The Sound toggle: on or off, remembered for next time.
func set_enabled(on: bool) -> void:
	enabled = on
	if make_sound:
		AudioServer.set_bus_mute(_bus(), not on)
	save_enabled(on)


## The volume slider (0 to 1), remembered for next time.
func set_volume(level: float) -> void:
	volume = clampf(level, 0.0, 1.0)
	if make_sound:
		AudioServer.set_bus_volume_db(_bus(), linear_to_db(maxf(volume, 0.001)))
	var settings := ConfigFile.new()
	settings.load(settings_path)
	settings.set_value("sound", "volume", volume)
	settings.save(settings_path)


static func load_volume() -> float:
	var settings := ConfigFile.new()
	if settings.load(settings_path) != OK:
		return 0.8
	return clampf(float(settings.get_value("sound", "volume", 0.8)), 0.0, 1.0)


static func load_enabled() -> bool:
	var settings := ConfigFile.new()
	if settings.load(settings_path) != OK:
		return true  # on by default
	return bool(settings.get_value("sound", "on", true))


static func save_enabled(on: bool) -> void:
	var settings := ConfigFile.new()
	settings.load(settings_path)  # keep anything else in there
	settings.set_value("sound", "on", on)
	settings.save(settings_path)


## What's going on in the scene: "weather" (a NightRules.weather_kind), "people" at the counter,
## "cooking" (something's on the stove), "open" (the night's running) and "minutes" (the clock).
func set_scene(scene: Dictionary) -> void:
	_target = mix(scene)
	_minutes = int(scene.get("minutes", _minutes))
	_weather = str(scene.get("weather", _weather))
	_open = bool(scene.get("open", _open))
	_busy = clampf(NightRules.arrivals_per_hour(_minutes) / 4.0, 0.0, 1.0)
	if make_sound:
		AudioServer.set_bus_effect_enabled(_bus(), 0, muffled(str(scene.get("weather", ""))))


## How far up each loop should be (0 to 1) for this scene.
static func mix(scene: Dictionary) -> Dictionary:
	var weather := str(scene.get("weather", ""))
	var people := int(scene.get("people", 0))
	var levels := {}
	for layer in LOOPS:
		levels[layer] = 0.0
	levels["hum"] = 0.6 if muffled(weather) else 1.0
	levels["simmer"] = 1.0 if bool(scene.get("open", false)) else 0.0
	levels["sizzle"] = 1.0 if bool(scene.get("cooking", false)) else 0.0
	levels["murmur"] = clampf((people - 1) / 4.0, 0.0, 1.0)  # one person just talks to the owner
	match weather:
		"drizzle":
			levels["drizzle"] = 1.0
		"rain":
			levels["rain"] = 1.0
			levels["drizzle"] = 0.5
		"breeze":
			levels["wind"] = 1.0
		"cold":
			levels["wind"] = 0.4
		"snow":
			levels["wind"] = 0.25
		"muggy":
			levels["cicadas"] = 1.0
	match weather:  # (the rain running off the tarp's edge; snow's hush)
		"rain":
			levels["runoff"] = 1.0
		"drizzle":
			levels["runoff"] = 0.3
		"snow":
			levels["hush"] = 1.0
	return levels


## Snow and fog hush everything.
static func muffled(weather: String) -> bool:
	return weather in ["snow", "fog"]


## Real seconds until the next car over the overpass: a few seconds when the street's busy
## (busy near 1), half a minute when it's quiet, from a roll between 0 and 1.
static func traffic_gap(busy: float, roll: float) -> float:
	return lerpf(30.0, 6.0, clampf(busy, 0.0, 1.0)) * (0.5 + clampf(roll, 0.0, 1.0))


## A one-off sound, a little different each time. delay: real seconds from now.
func play(sound: String, pitch: float = 1.0, delay: float = 0.0) -> void:
	if not enabled or not _made.has(sound):  # (not waiting for the loops: the opening's sounds are made first)
		return
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
		if not is_inside_tree():
			return
	var player := AudioStreamPlayer.new()
	player.stream = _made[sound]
	player.bus = BUS
	player.volume_db = tent_level(sound) + randf_range(-2.0, 1.0)
	player.pitch_scale = pitch * randf_range(0.92, 1.08)
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


## A TV caption's (or reaction's, or the recap's) sting: a cue on the Effects slider.
func sting(sound: String, why: String = "a sting") -> void:
	cue(sound, 1.0, 0.0, why)


## Something to be heard, through the cue table (SoundCues): a tent one-off (SOUNDS: under the
## weather's muffling, on the Sound slider) or an Effects sound (STINGS: straight to the
## speakers, on the Effects slider, in its pecking order, the tent and music dipping under it).
## Every cue's logged and counted, heard or not (autoplay has no audio device, so the log is
## how it's checked). why: what it's for, for the log.
func cue(sound: String, pitch: float = 1.0, delay: float = 0.0, why: String = "") -> void:
	var for_what := (" (%s)" % why) if why != "" else ""
	last_dropped = false
	if not STINGS.has(sound):
		if not is_tent_sound(sound):
			DebugLog.say("Sound", "no such sound: %s%s" % [sound, for_what])
			_count("dropped", "unknown")
			last_dropped = true
			return
		_count_played(sound, enabled)
		DebugLog.say("Sound", "tent: %s%s%s%s" % [sound, for_what, (" in %.1fs" % delay) if delay > 0.0 else "", "" if enabled else " · Sound off"])
		play(sound, pitch, delay)
		return
	var now := Time.get_ticks_msec() / 1000.0
	_playing = _playing.filter(func(p): return float(p["until"]) > now)
	var said := Cues.admit(sound, now, _playing, _last_at)
	if not bool(said["play"]):
		DebugLog.say("Sound", "%s dropped%s: %s" % [sound, for_what, {"busy": "a bigger sound's playing", "repeat": "it only just played", "gap": "too many at once"}[str(said["why"])]])
		_count("dropped", str(said["why"]))
		last_dropped = true
		return
	for i in said["cut"]:
		var cut: Dictionary = _playing[i]
		if is_instance_valid(cut["player"]):
			(cut["player"] as AudioStreamPlayer).stop()
			(cut["player"] as AudioStreamPlayer).queue_free()
		cut["until"] = now
		counts["cut"] = int(counts.get("cut", 0)) + 1
	var wait := float(said["delay"])
	if wait > 0.0:
		counts["delayed"] = int(counts.get("delayed", 0)) + 1
	var heard := make_sound and _built and _made.has(sound) and effects_enabled and effects_volume > 0.0
	var length := (_made[sound] as AudioStreamWAV).get_length() if _made.has(sound) else 1.0
	var entry := {"sound": sound, "rank": int(Cues.MIX.get(sound, {}).get("rank", 1)), "at": now + wait, "until": now + wait + length, "player": null}
	_playing.append(entry)
	_last_at[sound] = now + wait
	var duck := float(Cues.MIX.get(sound, {}).get("duck", 0.0))
	if duck > 0.0:
		_duck_depth = maxf(duck, _duck_depth if now < _duck_until + Cues.DUCK_RELEASE else 0.0)
		_duck_until = maxf(_duck_until, now + wait + length)
		counts["ducked"] = int(counts.get("ducked", 0)) + 1
	_count_played(sound, heard)
	DebugLog.say("Sound", "%s%s%s%s%s%s" % [sound, for_what, (" after %.2fs" % wait) if wait > 0.0 else "", (", cutting off %d" % said["cut"].size()) if not said["cut"].is_empty() else "",
		(", the tent and music down %.0fdB" % duck) if duck > 0.0 else "", "" if heard else " · not heard (%s)" % ("Effects off" if not effects_enabled or effects_volume <= 0.0 else "no sound device")])
	if not heard:
		return
	if wait > 0.0:
		await get_tree().create_timer(wait).timeout
		if not is_inside_tree() or float(entry["until"]) <= Time.get_ticks_msec() / 1000.0:
			return  # (cut off before it started)
	var player := AudioStreamPlayer.new()
	player.stream = _made[sound]
	player.bus = EFFECTS_BUS
	player.volume_db = float(STINGS[sound]) + (randf_range(-1.5, 0.5) if sound == "click" else 0.0)
	player.pitch_scale = pitch
	add_child(player)
	player.finished.connect(player.queue_free)
	entry["player"] = player
	player.play()


## A screen's sound (SoundCues.SCREENS: the 3am screens, the desk's ratings line, the edit),
## from anywhere: played by the tent's Ambience if there is one (none: nothing, as in a test of
## the screen alone). delay: real seconds from now.
static func screen(sound: String, why: String, delay: float = 0.0) -> void:
	if current != null and is_instance_valid(current) and current.is_inside_tree():
		current._screen(sound, why, delay)


func _screen(sound: String, why: String, delay: float) -> void:
	if delay > 0.0:
		await get_tree().create_timer(delay).timeout
		if not is_inside_tree():
			return
	cue(sound, 1.0, 0.0, why)


## A one-off in the tent (Ambience.SOUNDS, or the opening's: OpeningSounds.SOUNDS).
static func is_tent_sound(sound: String) -> bool:
	return SOUNDS.has(sound) or OpeningSounds.SOUNDS.has(sound) or CardSounds.SOUNDS.has(sound) or NightSounds.SOUNDS.has(sound)


static func tent_level(sound: String) -> float:
	return float(SOUNDS.get(sound, OpeningSounds.SOUNDS.get(sound, CardSounds.SOUNDS.get(sound, NightSounds.SOUNDS.get(sound, -18.0)))))


## Opening the bar in sound, under the loading screen (OpeningSounds.scene): each of its sounds
## at its time, until it's done or stop_opening (the loading screen gone). Counted in opening.
func open_up(reopening: bool) -> void:
	_opening_run += 1
	var mine := _opening_run
	opening = {"scene": "reopening" if reopening else "a new bar", "played": 0, "captions": 0, "stopped": false}
	DebugLog.say("Sound", "opening the bar in sound: %s (%d sounds over %.0fs)" % [opening["scene"], OpeningSounds.scene(reopening).size(), OpeningSounds.scene_seconds(reopening)])
	var started := Time.get_ticks_msec() / 1000.0
	for step in OpeningSounds.scene(reopening):
		var wait := float(step[0]) - (Time.get_ticks_msec() / 1000.0 - started)
		if wait > 0.0 and is_inside_tree():
			await get_tree().create_timer(wait).timeout
		if mine != _opening_run or not is_inside_tree():
			return
		opening["played"] = int(opening["played"]) + 1
		cue(str(step[1]), float(step[2]), 0.0, "opening the bar")


## How far up a loop should be: its scene's level, or nothing for the electric ones while the
## power's out (the power card: real silence).
static func loop_target(layer: String, level: float, out: bool) -> float:
	return 0.0 if out and DARK_LOOPS.has(layer) else level


## The power card: out, the hum and sizzle cut dead (not faded: real silence); back on, the
## bulbs tinking back one by one and the fridge shuddering into life, the loops fading back up.
## Logged and counted (counts["power_cut"]).
func power_cut(out: bool) -> void:
	if out == power_out:
		return
	power_out = out
	if out:
		for layer in DARK_LOOPS:
			if _level.has(layer):
				_level[layer] = 0.0
		counts["power_cut"] = int(counts.get("power_cut", 0)) + 1
		DebugLog.say("Sound", "the power's out: %s cut dead" % " and ".join(PackedStringArray(DARK_LOOPS)))
		return
	DebugLog.say("Sound", "the power's back: the bulbs and the fridge, %s fading back up" % " and ".join(PackedStringArray(DARK_LOOPS)))
	cue("open_bulb", 1.0, 0.0, "the lights back on")
	cue("open_bulb", 1.1, 0.3, "the lights back on")
	cue(CardSounds.POWER_BACK, 1.0, 0.6, "the fridge back on")


## 3am, closing up: the stools stacked and the tarp coming down. Counted (counts["closed_up"]).
func close_up() -> void:
	counts["closed_up"] = int(counts.get("closed_up", 0)) + 1
	cue("stools_stacked", 1.0, 0.0, "closing up: the stools stacked")
	cue("tarp_down", 1.0, 1.6, "closing up: the tarp coming down")


## The loading screen's gone: the rest of the opening isn't heard.
func stop_opening() -> void:
	if not opening.is_empty() and int(opening["played"]) < OpeningSounds.scene(opening["scene"] == "reopening").size():
		opening["stopped"] = true
		DebugLog.say("Sound", "opening the bar in sound: stopped after %d sounds (the loading screen's gone)" % int(opening["played"]))
	_opening_run += 1


## A crew caption's sound on the loading screen (OpeningSounds.CAPTIONS), if it has one.
func crew_caption(english: String) -> void:
	var sound := OpeningSounds.for_caption(english)
	if sound == "":
		return
	if not opening.is_empty():
		opening["captions"] = int(opening["captions"]) + 1
	cue(sound, 1.0, 0.0, "the loading screen's \"%s\"" % english)


## A night event's sound in the tent (SoundCues.EVENTS), if it has one: hooked to the night's
## events (bar/night_events.gd happened).
func event(kind: String, facts: Dictionary = {}, _about: Variant = null, _spot: Vector2 = Vector2.ZERO) -> void:
	if kind == "plant_played":  # a PD's card: slapped down on the desk, and its own sound in the scene
		var card := str(facts.get("card", ""))
		cue(CardSounds.DESK, 1.0, 0.0, "the %s card slapped down" % card.replace("_", " "))
		var own := Cues.card_sound(card, str(facts.get("what", "")))
		if card == "phone":
			ring_phone(str(facts.get("name", "")))
		elif card == "noraebang":
			noraebang_doors()
		elif own != "":
			cue(own, 1.0, 0.15, "the %s card" % card.replace("_", " "))
	if kind == "arrived" and NightSounds.WET.has(_weather):  # (in the wet: their umbrella shaken off at the tarp)
		cue("umbrella", 1.0, 0.9, "an umbrella shaken off")
	for each in Cues.EVENTS.get(kind, []):
		if not each.has("chance") or randf() < float(each["chance"]):
			cue(str(each["sound"]), float(each.get("pitch", 1.0)), float(each.get("delay", 0.0)), kind)


## The phone card: ringing (CardSounds.RING_EVERY apart) until their line picks it up
## (answer_phone), or it rings out after CardSounds.MOST_RINGS. One phone at a time (a new
## one hangs the last up). Counted in counts["phone"] {"calls", "rings", "answered", "rang_out"}.
func ring_phone(who: String) -> void:
	_phone_call += 1
	var mine := _phone_call
	ringing = who if who != "" else "someone"
	_count_phone("calls")
	DebugLog.say("Sound", "the phone ringing for %s, until they answer" % ringing)
	var rings := 0
	while mine == _phone_call and CardSounds.rings_again(rings):
		rings += 1
		_count_phone("rings")
		cue("card_phone", 1.0, 0.15 if rings == 1 else 0.0, "the phone card, ring %d" % rings)
		await get_tree().create_timer(CardSounds.RING_EVERY).timeout
		if not is_inside_tree():
			return
	if mine == _phone_call:
		_count_phone("rang_out")
		DebugLog.say("Sound", "the phone rang out after %d rings: %s never picked up" % [rings, ringing])
		ringing = ""


## Their line on the phone card's been said: the phone picked up, the ringing stops.
func answer_phone(who: String) -> void:
	if ringing == "" or (who != ringing and ringing != "someone"):
		return
	_phone_call += 1
	_count_phone("answered")
	DebugLog.say("Sound", "%s answered the phone" % ringing)
	ringing = ""
	cue(CardSounds.ANSWER, 1.0, 0.0, "the phone answered")


func _count_phone(what: String) -> void:
	if not counts.has("phone"):
		counts["phone"] = {}
	counts["phone"][what] = int(counts["phone"].get(what, 0)) + 1


## The noraebang card: the booth's door across the street opening a few times through the
## moment, the song louder each time (CardSounds.NORAEBANG_DOORS). Counted in counts["noraebang"].
func noraebang_doors() -> void:
	counts["noraebang"] = int(counts.get("noraebang", 0)) + 1
	DebugLog.say("Sound", "the noraebang's door opening %d times over %.0fs, louder each time" % [CardSounds.NORAEBANG_DOORS.size(), float(CardSounds.NORAEBANG_DOORS[-1][1])])
	for k in CardSounds.NORAEBANG_DOORS.size():
		var door: Array = CardSounds.NORAEBANG_DOORS[k]
		cue(str(door[0]), 1.0, 0.15 + float(door[1]), "the noraebang card, its door opening (%d of %d)" % [k + 1, CardSounds.NORAEBANG_DOORS.size()])


func _count_played(sound: String, heard: bool) -> void:
	_count("played", sound)
	if not heard:
		counts["muted"] = int(counts.get("muted", 0)) + 1


func _count(what: String, sound: String) -> void:
	if not counts.has(what):
		counts[what] = {}
	counts[what][sound] = int(counts[what].get(sound, 0)) + 1


func _process(delta: float) -> void:
	if make_sound:
		AudioServer.set_bus_volume_db(Cues.under_bus(), Cues.duck_db(Time.get_ticks_msec() / 1000.0, _duck_until, _duck_depth))
	if not _built:
		return
	for layer in LOOPS:
		var now: float = move_toward(float(_level[layer]), loop_target(str(layer), float(_target.get(layer, 0.0)), power_out), delta * FADE_PER_SECOND)
		_level[layer] = now
		(_loops[layer] as AudioStreamPlayer).volume_db = float(LOOPS[layer]) + linear_to_db(maxf(now, 0.001))
	for sound in _next:
		_next[sound] = float(_next[sound]) - delta
		if float(_next[sound]) > 0.0:
			continue
		match sound:
			"car":
				play("truck" if randf() < 0.2 else "car")
				_next[sound] = traffic_gap(_busy, randf())
			"scooter":
				play("scooter")
				_next[sound] = traffic_gap(_busy, randf()) * 5.0
			"subway":
				if _minutes < LAST_TRAIN:
					play("subway")
				_next[sound] = randf_range(70.0, 140.0)
			"tarp_flap":  # (the wind catching the tarp, now and then: logged and counted, as the counter's sounds)
				if NightSounds.WINDY.has(_weather):
					cue("tarp_flap", randf_range(0.9, 1.1), 0.0, "the wind catching the tarp")
				_next[sound] = randf_range(25.0, 60.0)
			"passersby":  # (people going by talking, more when the street's busy)
				if _open:
					cue("passersby", randf_range(0.9, 1.1), 0.0, "people going by, talking")
				_next[sound] = traffic_gap(_busy, randf()) * 4.0


## The Ambience bus: everything plays through it, so the toggle mutes it, and its low-pass
## filter (off unless it's snowing or foggy) muffles it.
static func _bus() -> int:
	Cues.under_bus()
	var index := AudioServer.get_bus_index(BUS)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, BUS)
		AudioServer.set_bus_send(index, AudioServer.get_bus_name(Cues.under_bus()))  # (so a sting can dip it)
		var muffle := AudioEffectLowPassFilter.new()
		muffle.cutoff_hz = 1100.0
		AudioServer.add_bus_effect(index, muffle)
		AudioServer.set_bus_effect_enabled(index, 0, false)
	return index


## The Effects bus: the stings and clicks play through it (its own slider and tick box), never
## muffled or ducked.
static func _effects_bus() -> int:
	var index := AudioServer.get_bus_index(EFFECTS_BUS)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, EFFECTS_BUS)
		AudioServer.set_bus_send(index, "Master")
	return index


## Makes the sounds (a frame apart, so the loading screen keeps moving), then starts the loops.
func _build() -> void:
	for sound in OpeningSounds.SOUNDS.keys() + SOUNDS.keys() + STINGS.keys() + LOOPS.keys():  # (the opening's first: it plays while the rest are made)
		if not _made.has(sound):
			_made[sound] = made(sound)
			if not is_inside_tree():
				return
			await get_tree().process_frame
	if not is_inside_tree():
		return
	for layer in LOOPS:
		var player := AudioStreamPlayer.new()
		player.name = "Loop_" + str(layer)
		player.stream = _made[layer]
		player.bus = BUS
		player.volume_db = -80.0
		add_child(player)
		player.play(randf() * LOOP_SECONDS * 0.8)  # so layers don't all start at the same spot
		_loops[layer] = player
		_level[layer] = 0.0
	_built = true
	for sound in NightSounds.SOUNDS.keys() + CardSounds.SOUNDS.keys():  # (the busier night's and the PD's cards' last: none's played before the night's started)
		if not _made.has(sound):
			_made[sound] = made(sound)
			if not is_inside_tree():
				return
			await get_tree().process_frame


# --- Making the sounds ------------------------------------------------------------------

## A sound to play: its pre-rendered file (sound/sound_files.gd), or made in code if it has none.
static func made(sound: String) -> AudioStreamWAV:
	return SoundFiles.read_or_make(sound, func(): return make(sound), LOOPS.has(sound))


## One sound, made from scratch.
## Each is a recipe of the kit's building blocks (sound/synth.gd); the kit's try-outs are
## made there (kit_sounds.gd).
static func make(sound: String) -> AudioStreamWAV:
	if KitSounds.SOUNDS.has(sound):
		return Synth.finish(KitSounds.make(sound), false)
	if OpeningSounds.SOUNDS.has(sound) or OpeningSounds.EXPECT.has(sound):
		return Synth.finish(OpeningSounds.make(sound), false)
	if TvSounds.EXPECT.has(sound):
		return Synth.finish(TvSounds.make(sound), false)
	if CardSounds.EXPECT.has(sound):
		return Synth.finish(CardSounds.make(sound), false)
	if NightSounds.EXPECT.has(sound):
		return Synth.finish(NightSounds.make(sound), false)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	var n := roundi((LOOP_SECONDS + CROSSFADE_SECONDS) * RATE)
	match sound:
		"hum":
			var hum := Synth.low(Synth.low(Synth.brown(n, rng), 140.0), 140.0)
			for i in n:
				hum[i] *= 0.8 + 0.2 * sin(TAU * 2.0 * i / (LOOP_SECONDS * RATE))
			return Synth.finish(hum, true)
		"drizzle":  # drizzle on the tarp: light taps ringing a little on the stretched plastic, a fine hiss
			var taps := Synth.biquad(Synth.drops(n, rng, 45.0 * LOOP_SECONDS, 90, 0.25), "band", 1800.0, 1.2)
			taps = Synth.mix(taps, 1.0, Synth.biquad(taps, "band", 650.0, 3.0), 0.5)  # (the tarp answering each)
			return Synth.finish(Synth.mix(taps, 1.0, Synth.high(Synth.white(n, rng), 3000.0), 0.08), true)
		"rain":  # a downpour drumming on the tarp: dense thumps with the tarp's boom, a heavy wash under them
			var drum := Synth.low(Synth.drops(n, rng, 320.0 * LOOP_SECONDS, 260, 0.2), 1400.0)
			drum = Synth.mix(drum, 1.0, Synth.biquad(drum, "band", 180.0, 2.0), 0.6)  # (the stretched tarp's low drum)
			var wash := Synth.mix(Synth.low(Synth.white(n, rng), 2200.0), 0.6, Synth.high(Synth.white(n, rng), 600.0), 0.25)
			return Synth.finish(Synth.mix(drum, 1.0, wash, 0.3), true)
		"wind":  # wind gusting round the tent: a body that swells and falls, gusts whistling at the top
			var body := Synth.low(Synth.brown(n, rng), 500.0)
			var gusts := Synth.band(Synth.white(n, rng), 300.0, 1200.0)
			var whistle := Synth.biquad(Synth.white(n, rng), "band", 900.0, 8.0)
			var p1 := rng.randf() * TAU
			var p2 := rng.randf() * TAU
			for i in n:
				var t := TAU * i / (LOOP_SECONDS * RATE)
				var swell := clampf(0.5 + 0.5 * (0.7 * sin(t + p1) + 0.3 * sin(3.0 * t + p2)), 0.0, 1.0)
				body[i] = body[i] * (0.35 + 0.65 * swell) + gusts[i] * swell * swell * 0.3 + whistle[i] * pow(swell, 4.0) * 0.5
			return Synth.finish(body, true)
		"runoff":  # the rain running off the tarp's edge: a steady trickle splashing on the pavement, bubbling
			var stream := Synth.band(Synth.white(n, rng), 900.0, 3500.0)
			var splash := Synth.high(Synth.drops(n, rng, 90.0 * LOOP_SECONDS, 120, 0.4), 1500.0)
			for i in n:
				stream[i] *= 0.6 + 0.4 * sin(TAU * 3.0 * i / (LOOP_SECONDS * RATE) + sin(TAU * 7.0 * i / (LOOP_SECONDS * RATE)))
			return Synth.finish(Synth.mix(stream, 0.5, splash, 1.0), true)
		"hush":  # snow's hush: a soft, airy stillness, the street gone quiet under it
			var air := Synth.band(Synth.white(n, rng), 2500.0, 7000.0)
			for i in n:
				air[i] *= 0.8 + 0.2 * sin(TAU * i / (LOOP_SECONDS * RATE))
			return Synth.finish(air, true)
		"simmer":  # a gentle, steady bubbling: lots of small, soft bubbles rather than a few pops
			var pot := Synth.scale(Synth.low(Synth.brown(n, rng), 300.0), 0.6)
			var bubbles := PackedFloat32Array()
			bubbles.resize(n)
			for _bubble in roundi(20.0 * LOOP_SECONDS):
				var start := rng.randi_range(0, n - 2000)
				var f0 := rng.randf_range(150.0, 400.0)
				var length := roundi(rng.randf_range(0.03, 0.08) * RATE)
				var amp := rng.randf_range(0.1, 0.35)
				var phase := 0.0
				for j in length:
					var u := float(j) / length
					phase += TAU * f0 / RATE  # a steady pitch: rising ones sounded like a pour
					bubbles[start + j] += sin(phase) * pow(sin(PI * u), 2.0) * amp
			return Synth.finish(Synth.mix(pot, 1.0, Synth.low(bubbles, 800.0), 1.0), true)
		"sizzle":
			var hiss := Synth.high(Synth.white(n, rng), 3500.0)
			var flicker := Synth.low(Synth.rectify(Synth.white(n, rng)), 15.0)
			var crackle := PackedFloat32Array()
			crackle.resize(n)
			for _crack in roundi(60.0 * LOOP_SECONDS):
				crackle[rng.randi_range(0, n - 1)] = rng.randf_range(-1.0, 1.0)
			crackle = Synth.high(crackle, 2000.0)
			for i in n:
				hiss[i] = hiss[i] * 0.35 * (0.4 + 2.0 * flicker[i]) + crackle[i] * 0.8
			return Synth.finish(hiss, true)
		"murmur":
			var room := PackedFloat32Array()
			room.resize(n)
			for _voice in 3:
				var low_hz := rng.randf_range(160.0, 320.0)
				var carrier := Synth.band(Synth.white(n, rng), low_hz, low_hz * 4.0)
				var envelope := Synth.syllables(n, rng)
				for i in n:
					room[i] += carrier[i] * envelope[i]
			return Synth.finish(room, true)
		"cicadas":  # cicadas on a muggy night: two, pulsing, swelling and easing but never gone (it fell near silent: 29 Nov)
			var song := PackedFloat32Array()
			song.resize(n)
			for cicada in 2:
				var f := rng.randf_range(4000.0, 4600.0)
				var pulse := rng.randf_range(45.0, 60.0)
				var p := rng.randf() * TAU
				var swells := 1.0 + cicada
				for i in n:
					var t := float(i) / RATE
					var beat := pow(maxf(0.0, sin(TAU * pulse * t)), 4.0)
					var swell := 0.65 + 0.35 * sin(TAU * swells * i / (LOOP_SECONDS * RATE) + p)
					song[i] += sin(TAU * f * t) * beat * swell
			return Synth.finish(song, true)
		"car", "truck":
			var truck := sound == "truck"
			var m := roundi((4.0 if truck else 2.8) * RATE)
			var rumble := Synth.low(Synth.brown(m, rng), 120.0 if truck else 220.0)
			var whoosh := Synth.band(Synth.white(m, rng), 400.0, 1500.0)
			var engine := 0.0
			for i in m:
				var u := float(i) / m
				var envelope := pow(sin(PI * u), 2.0)
				if truck:
					engine = 0.0
					for h in range(1, 5):
						engine += sin(TAU * 45.0 * h * i / RATE) / h
				rumble[i] = rumble[i] * envelope * 0.8 + whoosh[i] * pow(envelope, 3.0) * 0.5 + engine * envelope * 0.15
			return Synth.finish(rumble, false)
		"scooter":
			var m := roundi(3.5 * RATE)
			var buzz := PackedFloat32Array()
			buzz.resize(m)
			var phase := 0.0
			for i in m:
				var u := float(i) / m
				var f := 105.0 * (1.0 - 0.07 * tanh((u - 0.5) * 6.0))  # higher coming, lower going
				phase += TAU * f / RATE
				var saw := 0.0
				for h in range(1, 11):
					saw += sin(phase * h) / h
				var throb := 0.8 + 0.2 * sin(TAU * 22.0 * i / RATE)
				buzz[i] = saw * throb * pow(sin(PI * u), 1.5)
			return Synth.finish(Synth.low(buzz, 1800.0), false)
		"subway":
			var m := roundi(5.0 * RATE)
			var deep := Synth.low(Synth.brown(m, rng), 90.0)
			var rattle := Synth.band(Synth.white(m, rng), 200.0, 800.0)
			for i in m:
				var envelope := pow(sin(PI * float(i) / m), 2.0)
				var clack := pow(0.5 + 0.5 * sin(TAU * 9.0 * i / RATE), 2.0)
				deep[i] = deep[i] * envelope + rattle[i] * envelope * clack * 0.3
			return Synth.finish(deep, false)
		"clink":
			var m := roundi(0.6 * RATE)
			var glass := PackedFloat32Array()
			glass.resize(m)
			for hit in [[0.0, 1.0], [0.09, 0.4]]:  # glasses touch twice
				var start := roundi(float(hit[0]) * RATE)
				var partials := [[2950.0, 1.0], [4420.0, 0.6], [6280.0, 0.35], [8150.0, 0.2]]
				for k in partials.size():
					for i in range(start, m):
						var t := float(i - start) / RATE
						glass[i] += sin(TAU * float(partials[k][0]) * t) * float(partials[k][1]) * float(hit[1]) * exp(-t * (8.0 + k * 4.0))
			return Synth.finish(glass, false)
		"pour":  # mostly the splash of liquid into a glass, with only a hint of glug
			var m := roundi(0.8 * RATE)
			var splash := Synth.band(Synth.white(m, rng), 700.0, 3000.0)
			var pour := PackedFloat32Array()
			pour.resize(m)
			for i in m:
				var u := float(i) / m
				var t := float(i) / RATE
				var glug := 0.7 + 0.3 * sin(TAU * 6.0 * t)
				var envelope := minf(1.0, u / 0.08) * minf(1.0, (1.0 - u) / 0.3)
				pour[i] = splash[i] * glug * envelope
			return Synth.finish(pour, false)
		"scrape":
			var m := roundi(0.4 * RATE)
			var rub := Synth.band(Synth.white(m, rng), 400.0, 2500.0)
			var phase := 0.0
			for i in m:
				var u := float(i) / m
				phase += TAU * (70.0 + rng.randf_range(-15.0, 15.0)) / RATE
				var grip := pow(maxf(0.0, sin(phase)), 2.0)  # plastic legs sticking and slipping
				rub[i] = (rub[i] * (0.4 + grip) + sin(phase * 3.0) * grip * 0.3) * sin(PI * u)
			return Synth.finish(rub, false)
		"cash":
			var m := roundi(0.7 * RATE)
			var tin := PackedFloat32Array()
			tin.resize(m)
			var level := 1.0
			for drop_at in [0.0, 0.06, 0.13, 0.21, 0.3]:  # coins dropping into the tin
				var start := roundi(float(drop_at) * RATE)
				for _coin in 3:
					var f := rng.randf_range(1500.0, 5000.0)
					for i in range(start, m):
						var t := float(i - start) / RATE
						tin[i] += sin(TAU * f * t) * exp(-t * 25.0) * level * 0.5
				for i in range(start, mini(start + 66, m)):
					tin[i] += rng.randf_range(-1.0, 1.0) * level * 0.4
				level *= 0.7
			return Synth.finish(tin, false)
		"meow":
			var m := roundi(0.75 * RATE)
			var cry := PackedFloat32Array()
			cry.resize(m)
			var phase := 0.0
			for i in m:
				var u := float(i) / m
				var f := 480.0 + 380.0 * pow(sin(PI * u), 0.8) - 120.0 * u + 8.0 * sin(TAU * 6.0 * u)
				phase += TAU * f / RATE
				var openness := pow(sin(PI * u), 0.6)  # "m" closed, "eow" open
				var formant := 700.0 + 900.0 * openness
				var voice := 0.0
				for h in range(1, 11):
					var weight := exp(-pow((h * f - formant) / 600.0, 2.0)) + 0.3 / h
					voice += sin(phase * h) * weight
				cry[i] = voice * minf(1.0, u / 0.06) * pow(maxf(0.0, sin(PI * minf(1.0, u * 1.05))), 0.5)
			return Synth.finish(cry, false)
		"thunder":  # a crack, then a long low rumble rolling away
			var m := roundi(2.8 * RATE)
			var noise := Synth.white(m, rng)
			var crack := Synth.band(noise, 900.0, 4000.0)
			var rumble := Synth.low(Synth.low(noise, 160.0), 120.0)
			for i in m:
				var t := float(i) / RATE
				var roll_away := 0.7 + 0.3 * sin(TAU * 1.7 * t)  # (it rolls)
				noise[i] = crack[i] * exp(-t * 18.0) * 0.8 + rumble[i] * 6.0 * minf(1.0, t / 0.08) * exp(-t * 1.1) * roll_away
			return Synth.finish(noise, false)
		"sad":  # a soft, falling "aww": three slow notes down
			var m := roundi(1.6 * RATE)
			var aww := PackedFloat32Array()
			aww.resize(m)
			for note in [[0.0, 659.3], [0.35, 587.3], [0.7, 493.9]]:
				var start := roundi(float(note[0]) * RATE)
				for i in range(start, m):
					var t := float(i - start) / RATE
					var f := float(note[1]) * (1.0 - 0.02 * minf(1.0, t))  # sagging a touch
					aww[i] += (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * minf(1.0, t / 0.04) * exp(-t * 2.2)
			return Synth.finish(aww, false)
		"click":  # the desk's buttons: a soft tick
			var m := roundi(0.04 * RATE)
			var tick := PackedFloat32Array()
			tick.resize(m)
			for i in m:
				var t := float(i) / RATE
				tick[i] = (sin(TAU * 1800.0 * t) * 0.7 + rng.randf_range(-0.3, 0.3)) * exp(-t * 160.0)
			return Synth.finish(tick, false)
	return Synth.finish(PackedFloat32Array([0.0, 0.0]), false)
