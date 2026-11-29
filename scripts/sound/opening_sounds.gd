extends RefCounted
## Opening the bar in sound (sound step 1a): the loading screen as a scene you can hear under
## its captions, and the show's own theme. A new bar: the tarp unrolled and snapping taut, the
## poles clanking, the plastic stools set out, the generator pulled into life, the bulbs
## clicking on one by one, the gas ring's click-click-whoomp, the broth poured into the odeng
## pot and coming to the boil, the sign's neon buzzing on. Reopening: shorter (the tarp
## unzipped, the lights, the pot on). The crew's captions have theirs (a shutter for the
## casting photos, a meow for the cat auditions, typing for the subtitle team). Then the
## theme (an original fanfare, brass and drums, about six seconds, the same every night) under
## the series opener and "Previously on…"'s title card, and a two-second bumper of it in and
## out of the 3am screens. Each is a recipe of the kit (synth.gd); Ambience.make makes them,
## so each is found by its name alone. Nothing here is anyone's real theme or jingle.

const Synth = preload("res://scripts/sound/synth.gd")

## The tent's sounds (the Sound slider, as Ambience.SOUNDS), each one's loudness (dB).
const SOUNDS := {
	"open_tarp": -14.0, "open_unzip": -15.0, "open_poles": -16.0, "open_stools": -15.0,
	"open_generator": -15.0, "open_bulb": -17.0, "open_gas": -15.0, "open_pour": -17.0,
	"open_boil": -18.0, "open_neon": -23.0, "crew_shutter": -15.0, "crew_typing": -17.0,
}
## (The show's theme and its bumper are on the Effects slider: their levels are in Ambience.STINGS.)

## The scene: [seconds from the start, sound, pitch]. A bulb each time a bulb comes on.
const NEW_BAR := [
	[0.3, "open_tarp", 1.0], [2.0, "open_poles", 1.0], [3.4, "open_stools", 1.0],
	[5.2, "open_generator", 1.0], [8.4, "open_bulb", 1.0], [8.9, "open_bulb", 1.12],
	[9.3, "open_bulb", 0.94], [9.9, "open_bulb", 1.06], [11.0, "open_gas", 1.0],
	[12.8, "open_pour", 1.0], [14.6, "open_boil", 1.0], [16.6, "open_neon", 1.0],
]
const REOPEN := [
	[0.3, "open_unzip", 1.0], [1.6, "open_bulb", 1.0], [2.0, "open_bulb", 1.1],
	[2.5, "open_bulb", 0.95], [3.4, "open_gas", 1.0], [5.0, "open_boil", 1.0], [6.8, "open_neon", 1.0],
]

## The crew's captions on the loading screen (loading_screen.gd LINES, by their English):
## the sound each pops up with.
const CAPTIONS := {
	"CASTING THE OWNER…": "crew_shutter",
	"CAT AUDITIONS IN PROGRESS": "meow",
	"THE SUBTITLE TEAM'S TYPING…": "crew_typing",
}

## The theme: an original fanfare in C, brass over drums. [note or chord, beats].
const THEME_TEMPO := 132.0
const THEME := [
	["G4", 0.5], ["C5", 0.5],
	["E5", 1.0], ["D5", 0.5], ["E5", 0.5], ["G5", 1.5], ["-", 0.5],
	["A5", 1.0], ["G5", 0.5], ["E5", 0.5], ["D5", 1.0], ["C5", 0.5], ["D5", 0.5],
	[["C5", "E5", "G5", "C6"], 2.0],
]
## Under it: the bass's roots, one each bar (after the pickup).
const THEME_BASS := [["-", 1.0], ["C3", 4.0], ["F3", 2.0], ["G3", 2.0], ["C3", 2.0]]
## Where the theme's tune is (seconds, Hz), above the bass and drums (Synth.pitch_of from 200Hz):
## an A5 in its second bar, the last chord's top C.
const THEME_NOTES := [[2.6, 880.0], [4.3, 1046.5]]
## The bumper: the pickup and the last chord, with a fill.
const BUMPER := [["G4", 0.5], ["C5", 0.5], [["C5", "E5", "G5", "C6"], 2.0]]

## What each should measure (tools/check_sounds.py, as KitSounds.EXPECT). (In the tent they ring
## on a little; the theme's notes are checked above its bass: THEME_NOTES.)
const EXPECT := {
	"open_tarp": {"seconds": [1.0, 1.8], "noisy": true},
	"open_unzip": {"seconds": [0.9, 1.4], "noisy": true},
	"open_poles": {"seconds": [1.5, 2.2], "notes": [0.0, 0.32, 0.55]},
	"open_stools": {"seconds": [1.2, 2.0], "notes": [0.0, 0.35, 0.62, 0.98]},
	"open_generator": {"seconds": [2.6, 3.6]},
	"open_bulb": {"seconds": [0.8, 1.2], "pitch": [[0.2, 120.0]]},
	"open_gas": {"seconds": [1.6, 2.2], "notes": [0.0, 0.28]},
	"open_pour": {"seconds": [1.9, 2.5], "noisy": true},
	"open_boil": {"seconds": [2.2, 2.9]},
	"open_neon": {"seconds": [2.1, 2.7], "pitch": [[1.4, 120.0]]},
	"crew_shutter": {"seconds": [0.15, 0.4], "notes": [0.0, 0.09]},
	"crew_typing": {"seconds": [1.7, 2.3], "noisy": true},
	"theme": {"seconds": [5.8, 7.2], "notes": [0.0, 0.23, 0.45, 0.91, 1.14, 1.36]},
	"bumper": {"seconds": [2.2, 3.3], "notes": [0.0, 0.23, 0.45]},
}


## The scene of sounds for a new bar or a reopened one.
static func scene(reopening: bool) -> Array:
	return REOPEN if reopening else NEW_BAR


## How long the scene runs (seconds, to its last sound's start).
static func scene_seconds(reopening: bool) -> float:
	var steps := scene(reopening)
	return float(steps[steps.size() - 1][0])


## A loading-screen caption's sound ("" for none), by its English.
static func for_caption(english: String) -> String:
	return str(CAPTIONS.get(english, ""))


static func make(sound: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	match sound:
		"open_tarp":  # the tarp unrolled (a rustling, flapping roll), then snapping taut
			var roll := Synth.band(Synth.white(Synth.seconds(0.8), rng), 300.0, 5000.0)
			for i in roll.size():
				var t := float(i) / Synth.RATE
				roll[i] *= 0.35 + 0.65 * absf(sin(TAU * 7.0 * t + sin(TAU * 1.3 * t)))  # (its folds slapping as it unrolls)
			roll = Synth.shaped(roll, [[0.0, 0.0], [0.1, 0.5], [0.6, 0.8], [0.8, 0.3]])
			return Synth.in_tent(Synth.add(roll, _snap(rng), 0.8))
		"open_unzip":  # a long zip: its teeth ticking faster and faster, then easing off
			var zip := PackedFloat32Array()
			zip.resize(Synth.seconds(0.75))
			var at := 0.0
			while at < 0.7:
				var tooth := Synth.shaped(Synth.noise_band(0.006, rng, 2500.0, 9000.0), [[0.0, 1.0], [0.006, 0.0]])
				zip = Synth.add(zip, tooth, at, rng.randf_range(0.5, 1.0))
				at += lerpf(0.02, 0.006, sin(PI * at / 0.7))
			return Synth.in_tent(Synth.add(zip, Synth.scale(Synth.noise_band(0.75, rng, 1500.0, 6000.0), 0.15)))
		"open_poles":  # metal poles knocked together and slotted in: three clanks
			var poles := PackedFloat32Array()
			for hit in [[0.0, 1.0, 1.0], [0.32, 1.18, 0.8], [0.55, 0.9, 0.9]]:
				poles = Synth.add(poles, _clank(float(hit[1]), rng), float(hit[0]), float(hit[2]))
			return Synth.in_tent(poles)
		"open_stools":  # plastic stools set out on the street: hollow knocks, one by one
			var stools := PackedFloat32Array()
			for hit in [[0.0, 1.0], [0.35, 1.12], [0.62, 0.94], [0.98, 1.05]]:
				stools = Synth.add(stools, _stool(float(hit[1]), rng), float(hit[0]), rng.randf_range(0.7, 1.0))
			return Synth.in_tent(stools)
		"open_generator":  # the cord pulled twice; it coughs, catches and chugs into its hum
			var gen := PackedFloat32Array()
			for pull in [0.0, 0.75]:
				var cord := Synth.shaped(Synth.biquad(Synth.white(Synth.seconds(0.35), rng), "band", 1800.0, 2.0), [[0.0, 0.0], [0.05, 1.0], [0.3, 0.6], [0.35, 0.0]])
				gen = Synth.add(gen, cord, pull, 0.6)
				gen = Synth.add(gen, _chug(0.3, 11.0, rng), pull + 0.3, 0.5)  # (a cough)
			var engine := _chug(1.9, 22.0, rng)
			engine = Synth.shaped(engine, [[0.0, 0.0], [0.08, 1.0], [1.4, 0.8], [1.9, 0.0]])
			return Synth.in_tent(Synth.add(gen, engine, 1.15, 0.9))
		"open_bulb":  # a bulb clicking on: the switch's tink, then a buzz settling down
			var tink := Synth.add(Synth.shaped(Synth.noise_band(0.01, rng, 3000.0, 9000.0), [[0.0, 1.0], [0.01, 0.0]]), Synth.scale(Synth.bell(3400.0, 0.12, 2.7, 1.0, 30.0), 0.5))
			var buzz := _mains(0.55, rng)
			buzz = Synth.shaped(buzz, [[0.0, 0.0], [0.02, 1.0], [0.25, 0.5], [0.55, 0.0]])
			return Synth.in_tent(Synth.add(tink, buzz, 0.01, 0.7))
		"open_gas":  # the gas ring: the igniter's click, click, then the flame's whoomp
			var gas := PackedFloat32Array()
			for at in [0.0, 0.28]:
				var spark := Synth.add(Synth.shaped(Synth.noise_band(0.012, rng, 2000.0, 8000.0), [[0.0, 1.0], [0.012, 0.0]]), Synth.scale(Synth.bell(2600.0, 0.06, 1.5, 0.8, 50.0), 0.4))
				gas = Synth.add(gas, spark, at)
			var whoomp := Synth.biquad(Synth.brown(Synth.seconds(1.0), rng), "low", 400.0, 1.2)
			whoomp = Synth.mix(whoomp, 1.0, Synth.band(Synth.white(Synth.seconds(1.0), rng), 200.0, 1600.0), 0.25)
			whoomp = Synth.shaped(Synth.normalized(whoomp), [[0.0, 0.0], [0.06, 1.0], [0.25, 0.45], [1.0, 0.0]])
			return Synth.in_tent(Synth.add(gas, whoomp, 0.5, 0.9))
		"open_pour":  # broth poured into the pot: a gurgling stream
			var stream := Synth.band(Synth.white(Synth.seconds(1.8), rng), 250.0, 2500.0)
			var glug := 0.0
			for i in stream.size():
				if i % 600 == 0:
					glug = rng.randf_range(0.4, 1.0)
				stream[i] *= glug * (0.6 + 0.4 * sin(TAU * 9.0 * i / Synth.RATE))
			stream = Synth.add(stream, _bubbles(1.8, 8.0, rng), 0.0, 0.5)
			return Synth.in_tent(Synth.shaped(stream, [[0.0, 0.0], [0.1, 1.0], [1.5, 0.9], [1.8, 0.0]]))
		"open_boil":  # the pot coming to the boil: bubbles, few then many
			var boil := Synth.add(_bubbles(1.0, 6.0, rng), _bubbles(1.2, 30.0, rng), 0.9)
			boil = Synth.add(boil, Synth.scale(Synth.low(Synth.brown(Synth.seconds(2.1), rng), 250.0), 0.4))
			return Synth.in_tent(Synth.shaped(boil, [[0.0, 0.3], [1.0, 0.8], [1.7, 1.0], [2.1, 0.0]]))
		"open_neon":  # the sign's neon: flickering on, buzzing, then steady
			var neon := _mains(2.0, rng)
			var gate := Synth.envelope(neon.size(), [[0.0, 0.0], [0.05, 1.0], [0.12, 0.0], [0.3, 0.0], [0.33, 1.0], [0.4, 0.1], [0.55, 1.0], [0.62, 0.2], [0.7, 1.0], [1.7, 1.0], [2.0, 0.0]])
			for i in neon.size():
				neon[i] *= gate[i]
			return Synth.in_tent(neon)
		"crew_shutter":  # a casting photo: the camera's shutter (as the kit's)
			var click := Synth.shaped(Synth.noise_band(0.03, rng, 2000.0, 9000.0), [[0.0, 1.0], [0.03, 0.0]])
			click = Synth.add(click, Synth.scale(Synth.bell(3200.0, 0.05, 3.5, 1.0, 60.0), 0.4))
			var shutter := Synth.add(click.duplicate(), Synth.scale(click, 0.8), 0.09)
			shutter.resize(Synth.seconds(0.25))
			return shutter
		"crew_typing":  # the subtitle team typing: keys clacking in bursts, a space bar's thump
			var keys := PackedFloat32Array()
			keys.resize(Synth.seconds(1.6))
			var at := 0.0
			while at < 1.5:
				var key := Synth.add(Synth.shaped(Synth.noise_band(0.02, rng, 1500.0, 7000.0), [[0.0, 1.0], [0.02, 0.0]]),
					Synth.shaped(Synth.tone(rng.randf_range(500.0, 800.0), 0.03, "triangle"), [[0.0, 0.5], [0.03, 0.0]]))
				keys = Synth.add(keys, key, at, rng.randf_range(0.5, 1.0))
				at += rng.randf_range(0.06, 0.12) if rng.randf() < 0.85 else 0.3
			return Synth.in_tent(keys)
		"theme":
			return _fanfare(THEME, THEME_BASS, true, rng)
		"bumper":
			return _fanfare(BUMPER, [["-", 1.0], ["C3", 2.0]], false, rng)
	return PackedFloat32Array([0.0, 0.0])


## The tarp snapping taut: a crack of noise and a thump.
static func _snap(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var snap := Synth.shaped(Synth.noise_band(0.12, rng, 200.0, 4000.0), [[0.0, 1.0], [0.01, 0.8], [0.12, 0.0]])
	var thump := Synth.shaped(Synth.sweep(120.0, 60.0, 0.15), [[0.0, 1.0], [0.15, 0.0]])
	return Synth.add(snap, thump, 0.0, 0.7)


## A metal pole's clank: an inharmonic bell, short, with a knock.
static func _clank(pitch: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var ring := Synth.add(Synth.bell(620.0 * pitch, 0.9, 2.76, 3.0, 5.0), Synth.bell(1710.0 * pitch, 0.6, 1.41, 1.5, 8.0), 0.0, 0.5)
	var knock := Synth.shaped(Synth.noise_band(0.02, rng, 1000.0, 6000.0), [[0.0, 1.0], [0.02, 0.0]])
	return Synth.add(ring, knock, 0.0, 0.8)


## A plastic stool set down: a hollow knock (a low thud with a plasticky ring).
static func _stool(pitch: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var thud := Synth.shaped(Synth.sweep(260.0 * pitch, 180.0 * pitch, 0.12, "triangle"), [[0.0, 1.0], [0.12, 0.0]])
	var tap := Synth.shaped(Synth.biquad(Synth.white(Synth.seconds(0.08), rng), "band", 900.0 * pitch, 4.0), [[0.0, 1.0], [0.08, 0.0]])
	return Synth.add(thud, tap, 0.0, 0.8)


## A small engine chugging: low pops at rate a second, through the generator's casing.
static func _chug(secs: float, rate: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(Synth.seconds(secs))
	var at := 0.0
	while at < secs - 0.05:
		var pop := Synth.shaped(Synth.add(Synth.sweep(110.0, 55.0, 0.05, "saw"), Synth.scale(Synth.noise_band(0.05, rng, 100.0, 900.0), 0.6)), [[0.0, 1.0], [0.05, 0.0]])
		out = Synth.add(out, pop, at, rng.randf_range(0.7, 1.0))
		at += 1.0 / rate
	return Synth.clip(Synth.low(out, 1200.0), 1.5)


## Mains buzz (Korea's 60Hz, so it hums at 120): a bulb's or the neon's.
static func _mains(secs: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var hum := Synth.mix(Synth.tone(120.0, secs), 0.8, Synth.tone(240.0, secs), 0.35)
	hum = Synth.mix(hum, 1.0, Synth.tone(360.0, secs, "square"), 0.06)
	return Synth.mix(hum, 1.0, Synth.noise_band(secs, rng, 2000.0, 6000.0), 0.04)


## Bubbles: soft little rising blips, per_second of them.
static func _bubbles(secs: float, per_second: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(Synth.seconds(secs))
	for _bubble in roundi(per_second * secs):
		var f := rng.randf_range(250.0, 700.0)
		var length := rng.randf_range(0.03, 0.07)
		var blip := Synth.shaped(Synth.sweep(f, f * 1.6, length), [[0.0, 0.0], [length * 0.2, 1.0], [length, 0.0]])
		out = Synth.add(out, blip, rng.randf_range(0.0, secs - length), rng.randf_range(0.2, 0.6))
	return out


## Brass: two saws a little apart, softened, the attack a little brighter (a "blat").
static func _brass(hz: float, secs: float) -> PackedFloat32Array:
	var ring := secs + 0.15
	var horn := Synth.mix(Synth.tone(hz, ring, "saw"), 0.6, Synth.tone(hz * 1.004, ring, "saw"), 0.6)
	horn = Synth.mix(Synth.biquad(horn, "low", minf(hz * 4.0, 5000.0), 0.9), 1.0, Synth.biquad(horn, "low", minf(hz * 9.0, Synth.NYQUIST), 0.7), 0.35)
	return Synth.shaped(horn, [[0.0, 0.0], [0.03, 1.0], [0.1, 0.8], [maxf(0.12, ring - 0.12), 0.75], [ring, 0.0]])


static func _kick() -> PackedFloat32Array:
	return Synth.shaped(Synth.sweep(150.0, 45.0, 0.25), [[0.0, 1.0], [0.25, 0.0]])


static func _snare(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var rattle := Synth.shaped(Synth.noise_band(0.18, rng, 1200.0, 7000.0), [[0.0, 1.0], [0.18, 0.0]])
	return Synth.add(rattle, Synth.shaped(Synth.tone(190.0, 0.1, "triangle"), [[0.0, 0.8], [0.1, 0.0]]), 0.0, 0.6)


static func _crash(rng: RandomNumberGenerator) -> PackedFloat32Array:
	return Synth.shaped(Synth.noise_band(1.6, rng, 3500.0, 9500.0), [[0.0, 1.0], [0.1, 0.6], [1.6, 0.0]])


## The fanfare: the tune on brass, the bass under it, and the drums (a kick on each beat, the
## snare on two and four, a fill into the last chord, a crash on it). full: the whole theme
## (with its beat throughout); otherwise the bumper (just the fill and the crash).
static func _fanfare(tune: Array, bass: Array, full: bool, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var beat := 60.0 / THEME_TEMPO
	var horns := Synth.sequence(tune, THEME_TEMPO, func(hz, secs): return _brass(hz, secs))
	var low := Synth.sequence(bass, THEME_TEMPO, func(hz, secs): return _brass(hz, secs))
	var beats := 0.0
	for each in tune:
		beats += float(each[1])
	var last := beats - float(tune[tune.size() - 1][1])  # (the last chord's beat)
	var drums := PackedFloat32Array()
	if full:
		var b := 1.0
		while b < last - 1.0:
			drums = Synth.add(drums, _kick(), b * beat, 0.9)
			if int(b) % 2 == 0:
				drums = Synth.add(drums, _snare(rng), b * beat, 0.5)
			b += 1.0
	for k in 4:  # the fill
		drums = Synth.add(drums, _snare(rng), (last - 1.0 + k * 0.25) * beat, 0.35 + 0.1 * k)
	drums = Synth.add(drums, _kick(), last * beat, 1.0)
	drums = Synth.add(drums, _crash(rng), last * beat, 0.5)
	var out := Synth.add(Synth.scale(horns, 0.55), low, 0.0, 0.35)
	out = Synth.add(out, drums, 0.0, 0.6)
	out = Synth.reverb(out, 0.35, 0.12)
	return Synth.normalized(Synth.faded(Synth.clip(out, 1.2), 0.002, 0.3), 0.85)
