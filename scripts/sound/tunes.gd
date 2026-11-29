extends RefCounted
## The tunes that come in over the night's music (Music.over), handing back to it after:
## songs as reactions now (SoundCues.SONGS: an event bringing its own tune), and the PD's
## picks at the mixing desk later. Each is a short arrangement in code, from the kit
## (sound/synth.gd), of a composition in the public domain: never a show's own music or
## anyone's recording. Made once each (Music.tune_called), found by its name alone.
##
## `const Tunes = preload("res://scripts/sound/tunes.gd")` (no class_name).

const Synth = preload("res://scripts/sound/synth.gd")

## Each tune: its title, what it is (the Sound test's hover), and its level (dB) on the Music
## bus. The notes are below, [note or chord, beats] as Synth.sequence's.
const TUNES := {
	"happy_birthday": {"title": "Happy Birthday", "level": -6.0,
		"about": "Happy Birthday to You (the Hill sisters' tune, 1893; in the public domain), on a toy piano over an oom-pah-pah: for a birthday."},
	"can_can": {"title": "The Can-can", "level": -7.0,
		"about": "The Can-can (Offenbach's Infernal Galop, 1858), on brass over a galloping bass: a chase, chaos, the cat's theft."},
	"mountain_king": {"title": "In the Hall of the Mountain King", "level": -1.0,  # (sparse pizzicato: 6dB quieter on average than the others)
		"about": "In the Hall of the Mountain King (Grieg, 1875), on sneaky pizzicato, low and then again higher and faster: someone up to something."},
}

## What each should measure as a WAV (tools/check_sounds.py, as KitSounds.EXPECT).
const EXPECT := {
	"happy_birthday": {"seconds": [13.0, 15.5]},
	"can_can": {"seconds": [12.5, 14.5]},
	"mountain_king": {"seconds": [14.5, 17.0]},
}

## Happy Birthday in C, 3/4: the pickup, then eight bars.
const BIRTHDAY_TEMPO := 112.0
const BIRTHDAY := [
	["G4", 0.75], ["G4", 0.25],
	["A4", 1.0], ["G4", 1.0], ["C5", 1.0], ["B4", 2.0], ["G4", 0.75], ["G4", 0.25],
	["A4", 1.0], ["G4", 1.0], ["D5", 1.0], ["C5", 2.0], ["G4", 0.75], ["G4", 0.25],
	["G5", 1.0], ["E5", 1.0], ["C5", 1.0], ["B4", 1.0], ["A4", 1.0], ["F5", 0.75], ["F5", 0.25],
	["E5", 1.0], ["C5", 1.0], ["D5", 1.0], ["C5", 3.0],
]
## Each bar's chord: [root, the oom-pah-pah's two notes].
const BIRTHDAY_BARS := [
	["C3", ["E3", "G3"]], ["G2", ["D3", "B3"]], ["G2", ["D3", "B3"]], ["C3", ["E3", "G3"]],
	["C3", ["E3", "G3"]], ["F2", ["A3", "C4"]], ["G2", ["D3", "B3"]], ["C3", ["E3", "G3"]],
]

## The Can-can in C, in eighths (so the tempo's eighths a minute): eight bars of eight.
const CANCAN_TEMPO := 300.0
const CANCAN := [
	["C5", 4.0], ["D5", 1.0], ["F5", 1.0], ["E5", 1.0], ["D5", 1.0],
	["G5", 2.0], ["G5", 2.0], ["G5", 1.0], ["A5", 1.0], ["E5", 1.0], ["F5", 1.0],
	["D5", 2.0], ["D5", 2.0], ["D5", 1.0], ["F5", 1.0], ["E5", 1.0], ["D5", 1.0],
	["C5", 1.0], ["C6", 1.0], ["B5", 1.0], ["A5", 1.0], ["G5", 1.0], ["F5", 1.0], ["E5", 1.0], ["D5", 1.0],
	["C5", 4.0], ["D5", 1.0], ["F5", 1.0], ["E5", 1.0], ["D5", 1.0],
	["G5", 2.0], ["G5", 2.0], ["G5", 1.0], ["A5", 1.0], ["E5", 1.0], ["F5", 1.0],
	["D5", 2.0], ["D5", 2.0], ["D5", 1.0], ["F5", 1.0], ["E5", 1.0], ["D5", 1.0],
	["C5", 1.0], ["G5", 1.0], ["D5", 1.0], ["E5", 1.0], [["C5", "E5", "C6"], 2.0], ["-", 2.0],
]
## Each bar's chord under it: [root, fifth, the off-beats' chord].
const CANCAN_BARS := [
	["C3", "G2", ["E4", "G4"]], ["C3", "G2", ["E4", "G4"]], ["G2", "D3", ["F4", "B4"]], ["C3", "G2", ["E4", "G4"]],
	["C3", "G2", ["E4", "G4"]], ["C3", "G2", ["E4", "G4"]], ["G2", "D3", ["F4", "B4"]], ["C3", "G2", ["E4", "G4"]],
]

## In the Hall of the Mountain King in A minor, in eighths: the four-bar phrase, played low
## and then an octave up and a little faster.
const MOUNTAIN_TEMPO := 240.0
const MOUNTAIN_AGAIN_TEMPO := 270.0
const MOUNTAIN := [
	["A3", 1.0], ["B3", 1.0], ["C4", 1.0], ["D4", 1.0], ["E4", 1.0], ["C4", 1.0], ["E4", 2.0],
	["D#4", 1.0], ["B3", 1.0], ["D#4", 2.0], ["D4", 1.0], ["Bb3", 1.0], ["D4", 2.0],
	["A3", 1.0], ["B3", 1.0], ["C4", 1.0], ["D4", 1.0], ["E4", 1.0], ["C4", 1.0], ["E4", 1.0], ["A4", 1.0],
	["G4", 1.0], ["E4", 1.0], ["C4", 1.0], ["E4", 1.0], ["G4", 4.0],
]
## The bass under each bar, on every quarter.
const MOUNTAIN_BASS := ["A2", "B2", "A2", "E2"]


## The tune, made ("" or an unknown name: none).
static func make(tune: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(tune)
	var out := PackedFloat32Array()
	match tune:
		"happy_birthday":
			out = _birthday(rng)
		"can_can":
			out = _can_can(rng)
		"mountain_king":
			out = _mountain_king(rng)
		_:
			return null
	return Synth.finish(Synth.faded(out, 0.005, 0.4), false)


## How long it lasts, beats to seconds (for the tests, before it's made).
static func beats(notes: Array) -> float:
	var total := 0.0
	for each in notes:
		total += float(each[1])
	return total


static func _birthday(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var tune := Synth.sequence(BIRTHDAY, BIRTHDAY_TEMPO, func(hz, secs): return _toy_piano(hz, secs))
	var under := [["-", 1.0]]  # (the pickup)
	for bar in BIRTHDAY_BARS:
		under.append([bar[0], 1.0])
		under.append([bar[1], 1.0, 0.6])
		under.append([bar[1], 1.0, 0.6])
	under[under.size() - 2] = ["-", 1.0]  # (the last bar: just its root, ringing)
	under[under.size() - 1] = ["-", 1.0]
	var oompah := Synth.sequence(under, BIRTHDAY_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.2, 1.2), rng, 0.35, 0.993))
	var out := Synth.add(Synth.scale(tune, 0.7), oompah, 0.0, 0.45)
	return Synth.reverb(out, 0.4, 0.15)


static func _can_can(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var tune := Synth.sequence(CANCAN, CANCAN_TEMPO, func(hz, secs): return _brass(hz, secs))
	var under := []
	for bar in CANCAN_BARS:
		for _half in 2:
			under.append([bar[0], 1.0])
			under.append([bar[2], 1.0, 0.55])
			under.append([bar[1], 1.0])
			under.append([bar[2], 1.0, 0.55])
	var gallop := Synth.sequence(under, CANCAN_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.08, 0.4), rng, 0.45, 0.99))
	var hats := PackedFloat32Array()
	var eighth := 60.0 / CANCAN_TEMPO
	for i in int(beats(CANCAN)) - 2:
		if i % 2 == 1:
			hats = Synth.add(hats, _hat(rng), i * eighth, 0.5)
	var out := Synth.add(Synth.scale(tune, 0.6), gallop, 0.0, 0.45)
	out = Synth.add(out, hats, 0.0, 0.25)
	return Synth.reverb(out, 0.3, 0.1)


static func _mountain_king(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var low := _mountain_phrase(MOUNTAIN, MOUNTAIN_TEMPO, 0.0, rng)
	var high := []
	for each in MOUNTAIN:
		high.append([_octave_up(str(each[0])), each[1]])
	var again := _mountain_phrase(high, MOUNTAIN_AGAIN_TEMPO, 12.0, rng)
	var out := Synth.concat([low, again])
	return Synth.reverb(out, 0.45, 0.14)


## The phrase on pizzicato, a reedy bassoon-ish doubling it quietly, the bass on each quarter.
static func _mountain_phrase(notes: Array, tempo: float, bass_up: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var pizz := Synth.sequence(notes, tempo, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.1, 0.35), rng, 0.55, 0.985))
	var reed := Synth.sequence(notes, tempo, func(hz, secs): return _reed(hz, secs))
	var under := []
	for bar_bass in MOUNTAIN_BASS:
		for _quarter in 4:
			under.append([Synth.note_hz(bar_bass) * pow(2.0, bass_up / 12.0), 2.0])
	var bass := Synth.sequence(under, tempo, func(hz, secs): return Synth.pluck(hz, minf(secs, 0.3), rng, 0.3, 0.98))
	var out := Synth.add(Synth.scale(pizz, 0.7), reed, 0.0, 0.18)
	out = Synth.add(out, bass, 0.0, 0.5)
	out.resize(Synth.seconds(beats(notes) * 60.0 / tempo))
	return out


static func _octave_up(note: String) -> String:
	var octave := int(note.substr(note.length() - 1))
	return note.substr(0, note.length() - 1) + str(octave + 1)


## A toy piano: a bright little bell over a sine that dies away.
static func _toy_piano(hz: float, secs: float) -> PackedFloat32Array:
	var ring := minf(secs + 0.5, 1.6)
	var body := Synth.shaped(Synth.tone(hz, ring), [[0.0, 1.0], [ring, 0.0]])
	return Synth.mix(Synth.bell(hz, ring, 4.0, 1.2, 5.0), 0.45, body, 0.6)


## Brass: a saw softened, swelling in a touch and falling off at the end of its note.
static func _brass(hz: float, secs: float) -> PackedFloat32Array:
	var length := maxf(secs * 0.9, 0.08)
	var horn := Synth.low(Synth.tone(hz, length, "saw"), 1800.0)
	return Synth.shaped(horn, [[0.0, 0.0], [0.025, 1.0], [length * 0.6, 0.8], [length, 0.0]])


## A reed, a bit like a bassoon: a square softened, short and detached.
static func _reed(hz: float, secs: float) -> PackedFloat32Array:
	var length := maxf(secs * 0.6, 0.06)
	var reed := Synth.low(Synth.tone(hz, length, "square"), 900.0)
	return Synth.shaped(reed, [[0.0, 0.0], [0.02, 1.0], [length, 0.0]])


## A closed hi-hat's tick.
static func _hat(rng: RandomNumberGenerator) -> PackedFloat32Array:
	return Synth.shaped(Synth.noise_band(0.06, rng, 6000.0, 10000.0), [[0.0, 1.0], [0.06, 0.0]])
