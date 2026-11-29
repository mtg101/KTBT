extends RefCounted
## The tunes that come in over the night's music (Music.over), handing back to it after:
## songs as reactions now (SoundCues.SONGS: an event bringing its own tune), and the PD's
## picks at the mixing desk later. Each is a short arrangement in code, from the kit
## (sound/synth.gd), of a composition in the public domain: never a show's own music or
## anyone's recording. Made once each (Music.tune_called), found by its name alone. Each
## has a mood (the PD's desk groups its picks by it: Tunes.moods(), Tunes.by_mood()).
##
## `const Tunes = preload("res://scripts/sound/tunes.gd")` (no class_name).

const Synth = preload("res://scripts/sound/synth.gd")

## Each tune: its title, its mood, what it is (the Sound test's hover), and its level (dB) on
## the Music bus. The notes are below, [note or chord, beats] as Synth.sequence's.
const TUNES := {
	"happy_birthday": {"title": "Happy Birthday", "mood": "birthday", "level": -6.0,
		"about": "Happy Birthday to You (the Hill sisters' tune, 1893; in the public domain), on a toy piano over an oom-pah-pah: for a birthday."},
	"can_can": {"title": "The Can-can", "mood": "chaos", "level": -7.0,
		"about": "The Can-can (Offenbach's Infernal Galop, 1858), on brass over a galloping bass: a chase, chaos, the cat's theft."},
	"mountain_king": {"title": "In the Hall of the Mountain King", "mood": "sneaky", "level": -1.0,  # (sparse pizzicato: 6dB quieter on average than the others)
		"about": "In the Hall of the Mountain King (Grieg, 1875), on sneaky pizzicato, low and then again higher and faster: someone up to something."},
	"canon": {"title": "Pachelbel's Canon", "mood": "heartfelt", "level": -7.0,
		"about": "Pachelbel's Canon in D (about 1680 to 1706), on strings over its ground bass, a second violin coming in behind the first as a round: a reunion, a proposal, the tearful bit."},
	"mars": {"title": "Mars, from The Planets", "mood": "showdown", "level": -0.5,
		"about": "Mars, the Bringer of War, from Holst's The Planets (1914 to 1916), its five-beat drumming on low strings and timpani, the brass coming in over it and building: the bill fight, a rival walking in."},
	"saeya_saeya": {"title": "Saeya saeya (Blue Bird)", "mood": "sad", "level": -9.5,
		"about": "Saeya saeya, the Blue Bird folk song from the Donghak uprising (1894), sung as a lullaby: three notes, the middle line a fifth higher, on a bamboo flute over a plucked zither: a confession, a sad goodbye."},
	"bumblebee": {"title": "Flight of the Bumblebee", "mood": "rush", "level": -7.5,
		"about": "Flight of the Bumblebee (Rimsky-Korsakov, 1900), buzzing chromatic sixteenths on a fiddle over plucked chords: the cat's theft, a kitchen panic, a rush."},
}

## What each should measure as a WAV (tools/check_sounds.py, as KitSounds.EXPECT).
const EXPECT := {
	"happy_birthday": {"seconds": [13.0, 15.5]},
	"can_can": {"seconds": [12.5, 14.5]},
	"mountain_king": {"seconds": [14.5, 17.0]},
	"canon": {"seconds": [25.5, 28.5]},
	"mars": {"seconds": [15.0, 18.0], "notes": [0.0, 0.119, 0.238, 0.357, 0.714, 1.071]},
	"saeya_saeya": {"seconds": [31.0, 34.0]},
	"bumblebee": {"seconds": [12.5, 15.5]},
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

## Pachelbel's Canon in D, in quarters: the ground bass (a half note each) and a harp
## picking out its eight chords, twice; the first violin's half notes, then its quarters, the second violin
## playing the first's half notes behind it (the round); then the last D, ringing.
const CANON_TEMPO := 84.0
const CANON_BASS := ["D3", "A2", "B2", "F#2", "G2", "D2", "G2", "A2"]
const CANON_CHORDS := [["F#3", "A3", "D4"], ["E3", "A3", "C#4"], ["F#3", "B3", "D4"], ["F#3", "A3", "C#4"],
	["G3", "B3", "D4"], ["F#3", "A3", "D4"], ["G3", "B3", "D4"], ["E3", "A3", "C#4"]]
const CANON_FIRST := [["F#5", 2.0], ["E5", 2.0], ["D5", 2.0], ["C#5", 2.0], ["B4", 2.0], ["A4", 2.0], ["B4", 2.0], ["C#5", 2.0]]
const CANON_QUARTERS := [["D5", 1.0], ["F#5", 1.0], ["A5", 1.0], ["G5", 1.0], ["F#5", 1.0], ["D5", 1.0], ["F#5", 1.0], ["E5", 1.0],
	["D5", 1.0], ["B4", 1.0], ["D5", 1.0], ["A5", 1.0], ["G5", 1.0], ["B5", 1.0], ["A5", 1.0], ["G5", 1.0]]
const CANON_END := 4.0  # (beats: the last D)

## Mars in 5/4, quarters at the tempo: the drumming (a triplet, two quarters, two eighths, a
## quarter) on G for eight bars, louder each bar; the brass from the third bar, climbing to
## the clash at the end; then one last hit.
const MARS_TEMPO := 168.0
const MARS_RHYTHM := [1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0, 1.0, 1.0, 0.5, 0.5, 1.0]
const MARS_BARS := 8
const MARS_BRASS := [["-", 10.0], ["G3", 5.0], ["D4", 3.0], ["Db4", 2.0], ["G3", 5.0], ["Eb4", 3.0], ["D4", 2.0],
	[["G3", "D4", "G4"], 5.0], [["Ab3", "Eb4", "Ab4"], 3.0], [["G3", "D4", "G4"], 2.0], [["G2", "G3", "D4", "G4"], 3.0]]

## Saeya saeya in 3/4 on its three notes (D, G, A), starting on G and ending on D; the third
## line the same shape a fifth up (A, D, E). Four lines of four bars, then the D held.
const SAEYA_TEMPO := 96.0
const SAEYA := [
	["G4", 2.0], ["A4", 1.0], ["G4", 2.0], ["A4", 1.0], ["A4", 1.0], ["G4", 1.0], ["A4", 1.0], ["G4", 3.0],
	["G4", 1.0], ["A4", 1.0], ["G4", 1.0], ["D4", 2.0], ["G4", 1.0], ["A4", 2.0], ["G4", 1.0], ["D4", 3.0],
	["D5", 2.0], ["E5", 1.0], ["D5", 2.0], ["E5", 1.0], ["E5", 1.0], ["D5", 1.0], ["E5", 1.0], ["D5", 3.0],
	["A4", 1.0], ["G4", 1.0], ["A4", 1.0], ["G4", 2.0], ["D4", 1.0], ["G4", 2.0], ["A4", 1.0], ["D4", 6.0],
]

## Flight of the Bumblebee in A minor, in sixteenths (so the tempo's sixteenths a minute): the
## fall from the top, the buzzing theme three times, up a fourth once, back again, a run up
## and the last chord.
const BEE_TEMPO := 560.0
const BEE_FALL := ["E6", "D#6", "D6", "C#6", "D6", "C#6", "C6", "B5", "C6", "B5", "Bb5", "A5", "G#5", "G5", "F#5", "F5",
	"E5", "D#5", "D5", "C#5", "D5", "C#5", "C5", "B4", "C5", "B4", "Bb4", "A4", "G#4", "G4", "F#4", "F4"]
const BEE_THEME := ["E5", "D#5", "D5", "C#5", "C5", "F5", "E5", "D#5", "E5", "D#5", "D5", "C#5", "C5", "C#5", "D5", "D#5"]
const BEE_THEME_UP := ["A5", "G#5", "G5", "F#5", "F5", "Bb5", "A5", "G#5", "A5", "G#5", "G5", "F#5", "F5", "F#5", "G5", "G#5"]
const BEE_RUN := ["E5", "F5", "F#5", "G5", "G#5", "A5", "B5"]
## Each part's chords under it, on every eighth: [bass, the off-beat's chord].
const BEE_CHORDS := {"fall": ["E2", ["G#3", "D4"]], "theme": ["A2", ["C4", "E4"]], "up": ["D3", ["F4", "A4"]]}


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
		"canon":
			out = _canon(rng)
		"mars":
			out = _mars(rng)
		"saeya_saeya":
			out = _saeya(rng)
		"bumblebee":
			out = _bumblebee(rng)
		_:
			return null
	return Synth.finish(Synth.faded(out, 0.005, 0.4), false)


## How long it lasts, beats to seconds (for the tests, before it's made).
static func beats(notes: Array) -> float:
	var total := 0.0
	for each in notes:
		total += float(each[1])
	return total


## Every mood a tune has, sorted.
static func moods() -> Array:
	var found := []
	for tune in TUNES:
		var mood := str(TUNES[tune]["mood"])
		if not found.has(mood):
			found.append(mood)
	found.sort()
	return found


## The tunes with that mood.
static func by_mood(mood: String) -> Array:
	return TUNES.keys().filter(func(tune): return str(TUNES[tune]["mood"]) == mood)


## How long the tune's notes last (seconds), before it's made; 0 for an unknown one.
static func seconds_of(tune: String) -> float:
	match tune:
		"happy_birthday":
			return beats(BIRTHDAY) * 60.0 / BIRTHDAY_TEMPO
		"can_can":
			return beats(CANCAN) * 60.0 / CANCAN_TEMPO
		"mountain_king":
			return beats(MOUNTAIN) * 60.0 * (1.0 / MOUNTAIN_TEMPO + 1.0 / MOUNTAIN_AGAIN_TEMPO)
		"canon":
			return beats(_canon_first_violin()) * 60.0 / CANON_TEMPO
		"mars":
			return beats(MARS_BRASS) * 60.0 / MARS_TEMPO
		"saeya_saeya":
			return beats(SAEYA) * 60.0 / SAEYA_TEMPO
		"bumblebee":
			return beats(_bee_notes()) * 60.0 / BEE_TEMPO
	return 0.0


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


static func _canon(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var first := Synth.low(Synth.sequence(_canon_first_violin(), CANON_TEMPO, func(hz, secs): return _strings(hz, secs)), 3200.0)
	var second_notes := [["-", beats(CANON_FIRST)]]
	for each in CANON_FIRST:
		second_notes.append([_octave_down(str(each[0])), each[1]])
	second_notes.append(["D4", CANON_END])
	var second := Synth.low(Synth.sequence(second_notes, CANON_TEMPO, func(hz, secs): return _strings(hz, secs)), 2600.0)
	var bass_notes := []
	for _time in 2:
		for note in CANON_BASS:
			bass_notes.append([note, 2.0])
	bass_notes.append(["D2", CANON_END])
	var bass := Synth.low(Synth.sequence(bass_notes, CANON_TEMPO, func(hz, secs): return _strings(hz, secs)), 900.0)
	var harp_notes := []  # (a harp picking out each chord, an eighth a note: the harmony)
	for _time in 2:
		for chord in CANON_CHORDS:
			for note in [chord[0], chord[1], chord[2], chord[1]]:
				harp_notes.append([_octave_up(str(note)), 0.5])
	var harp := Synth.sequence(harp_notes, CANON_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.6, 1.2), rng, 0.4, 0.995))
	var out := Synth.add(Synth.scale(first, 0.5), second, 0.0, 0.3)
	out = Synth.add(out, bass, 0.0, 0.4)
	out = Synth.add(out, harp, 0.0, 0.3)
	return Synth.reverb(out, 0.6, 0.22)


## The first violin's line: its half notes, its quarters, the last D.
static func _canon_first_violin() -> Array:
	var notes := CANON_FIRST.duplicate()
	notes.append_array(CANON_QUARTERS)
	notes.append(["D5", CANON_END])
	return notes


static func _mars(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var drum_notes := []
	for bar in MARS_BARS:
		var level := 0.45 + 0.55 * float(bar) / float(MARS_BARS - 1)
		for each in MARS_RHYTHM:
			drum_notes.append([["G2", "G3"], each, level])
	var drumming := Synth.sequence(drum_notes, MARS_TEMPO, func(hz, secs): return _col_legno(hz, secs, rng))
	var timps := PackedFloat32Array()
	var bar_secs := beats(MARS_RHYTHM.map(func(each): return ["G2", each])) * 60.0 / MARS_TEMPO
	for bar in MARS_BARS + 1:
		timps = Synth.add(timps, _timpani(Synth.note_hz("G1"), rng), bar * bar_secs, 0.4 + 0.6 * float(bar) / float(MARS_BARS))
	var brass := Synth.sequence(MARS_BRASS, MARS_TEMPO, func(hz, secs): return _horn(hz, secs))
	var out := Synth.add(Synth.scale(drumming, 0.55), timps, 0.0, 0.5)
	out = Synth.add(out, brass, 0.0, 0.5)
	return Synth.reverb(out, 0.55, 0.16)


static func _saeya(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var flute := Synth.sequence(SAEYA, SAEYA_TEMPO, func(hz, secs): return _flute(hz, secs, rng))
	var zither_notes := []  # (each bar: the low D, then G and A together, plucked)
	@warning_ignore("integer_division")
	var bars := int(beats(SAEYA)) / 3
	for bar in bars:
		if bar == bars - 1:
			zither_notes.append(["D3", 3.0])
		else:
			zither_notes.append(["D3", 1.5])
			zither_notes.append([["G3", "A3"], 1.5, 0.7])
	var zither := Synth.sequence(zither_notes, SAEYA_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.8, 2.0), rng, 0.35, 0.997))
	var drum := PackedFloat32Array()  # (a soft drum on each bar's first beat)
	for bar in bars:
		drum = Synth.add(drum, _soft_drum(rng), bar * 3.0 * 60.0 / SAEYA_TEMPO, 0.6)
	var out := Synth.add(Synth.scale(flute, 0.6), zither, 0.0, 0.4)
	out = Synth.add(out, drum, 0.0, 0.25)
	return Synth.reverb(out, 0.7, 0.25)


static func _bumblebee(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var fiddle := Synth.sequence(_bee_notes(), BEE_TEMPO, func(hz, secs): return _fiddle(hz, secs))
	var under := []
	for part in _bee_parts():
		var chords: Array = BEE_CHORDS[part[0]]
		@warning_ignore("integer_division")
		var quarters := int(part[1]) / 4
		for _quarter in quarters:
			under.append([chords[0], 2.0])
			under.append([chords[1], 2.0, 0.6])
	under.append([["A2", "A3"], 4.0])
	var plucked := Synth.sequence(under, BEE_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.1, 0.35), rng, 0.5, 0.99))
	var out := Synth.add(Synth.scale(fiddle, 0.55), plucked, 0.0, 0.45)
	return Synth.reverb(out, 0.3, 0.1)


## The Bumblebee's parts, in order: [which chords, how many sixteenths].
static func _bee_parts() -> Array:
	return [["fall", BEE_FALL.size()], ["theme", 48], ["up", 16], ["theme", 16], ["fall", 8]]


## The fiddle's notes: every part, a sixteenth a note, then the run up and the last A.
static func _bee_notes() -> Array:
	var notes := []
	for note in BEE_FALL:
		notes.append([note, 1.0])
	for _time in 3:
		for note in BEE_THEME:
			notes.append([note, 1.0])
	for note in BEE_THEME_UP:
		notes.append([note, 1.0])
	for note in BEE_THEME:
		notes.append([note, 1.0])
	for note in BEE_RUN:
		notes.append([note, 1.0])
	notes.append(["-", 1.0])  # (a breath before the last chord)
	notes.append([["A4", "C5", "E5", "A5"], 4.0])
	return notes


static func _octave_down(note: String) -> String:
	var octave := int(note.substr(note.length() - 1))
	return note.substr(0, note.length() - 1) + str(octave - 1)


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


## Strings: two saws a hair apart, bowed in and held a touch past their beat so the line
## runs on (softened after, a whole line at once: quicker than a note at a time, the same).
static func _strings(hz: float, secs: float) -> PackedFloat32Array:
	var length := maxf(secs + 0.15, 0.4)
	var bowed := Synth.mix(Synth.tone(hz * 1.003, length, "saw"), 0.5, Synth.tone(hz * 0.997, length, "saw"), 0.5)
	return Synth.shaped(bowed, [[0.0, 0.0], [0.12, 1.0], [length - 0.15, 0.85], [length, 0.0]])


## Strings struck with the wood of the bow (col legno, Mars' drumming): a dry, short knock.
static func _col_legno(hz: float, secs: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var knock := Synth.pluck(hz, minf(secs * 0.8, 0.25), rng, 0.75, 0.97)
	var wood := Synth.shaped(Synth.noise_band(0.03, rng, 800.0, 3000.0), [[0.0, 1.0], [0.03, 0.0]])
	return Synth.add(knock, wood, 0.0, 0.5)


## A timpani: a low boom dying away, with the stick's thud.
static func _timpani(hz: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var boom := Synth.shaped(Synth.mix(Synth.tone(hz, 1.4), 1.0, Synth.tone(hz * 1.5, 1.4), 0.3), [[0.0, 1.0], [0.2, 0.6], [1.4, 0.0]])
	var thud := Synth.shaped(Synth.noise_band(0.08, rng, 60.0, 400.0), [[0.0, 1.0], [0.08, 0.0]])
	return Synth.add(boom, thud, 0.0, 0.6)


## A horn: a saw and a square softened, swelling in slowly and held to the end of its note.
static func _horn(hz: float, secs: float) -> PackedFloat32Array:
	var length := maxf(secs * 0.95, 0.2)
	var horn := Synth.mix(Synth.low(Synth.tone(hz, length, "saw"), 1300.0), 0.7, Synth.low(Synth.tone(hz, length, "square"), 600.0), 0.4)
	return Synth.shaped(horn, [[0.0, 0.0], [minf(0.18, length * 0.4), 0.9], [length * 0.85, 1.0], [length, 0.0]])


## A bamboo flute, a bit like a daegeum: a sine and a little of its octave, a slow vibrato
## coming in as the note's held, and the breath under it.
static func _flute(hz: float, secs: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var length := maxf(secs * 0.97, 0.2)
	var n := Synth.seconds(length)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		phase += hz * (1.0 + 0.008 * sin(TAU * 5.0 * t) * minf(t / 0.4, 1.0)) / Synth.RATE
		out[i] = sin(TAU * phase) + 0.2 * sin(2.0 * TAU * phase)
	var breath := Synth.noise_band(length, rng, 1500.0, 5000.0)
	out = Synth.add(out, breath, 0.0, 0.06)
	return Synth.shaped(out, [[0.0, 0.0], [0.09, 1.0], [length * 0.8, 0.85], [length, 0.0]])


## A fiddle: a saw softened a little, short and bright, for the bee's sixteenths.
static func _fiddle(hz: float, secs: float) -> PackedFloat32Array:
	var length := maxf(secs * 0.95, 0.05)
	var bowed := Synth.low(Synth.tone(hz, length, "saw"), 3500.0)
	return Synth.shaped(bowed, [[0.0, 0.0], [0.008, 1.0], [length, 0.6]])


## A soft drum, a bit like a buk struck gently: a low thump.
static func _soft_drum(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var thump := Synth.shaped(Synth.tone(Synth.note_hz("D2"), 0.35), [[0.0, 1.0], [0.35, 0.0]])
	return Synth.add(thump, Synth.shaped(Synth.noise_band(0.05, rng, 80.0, 300.0), [[0.0, 1.0], [0.05, 0.0]]), 0.0, 0.5)


## A closed hi-hat's tick.
static func _hat(rng: RandomNumberGenerator) -> PackedFloat32Array:
	return Synth.shaped(Synth.noise_band(0.06, rng, 6000.0, 10000.0), [[0.0, 1.0], [0.06, 0.0]])
