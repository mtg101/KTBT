extends RefCounted
## The kit's try-outs (sound step 1a): one short recipe for each of synth.gd's building
## blocks, so each can be heard in the Sound test (Options) and checked as a WAV
## (tools/export_sounds.gd, tools/check_sounds.py) before the real sounds are made from
## them (opening the bar, the PD's cards, the TV pops: SOUND.md). None of these plays in a
## night yet; each is the start of the sound it's named for. Ambience.make makes these too,
## so every sound is found by its name alone.

const Synth = preload("res://scripts/sound/synth.gd")

## Each try-out's loudness in the Sound test (dB), as Ambience.STINGS'.
const SOUNDS := {
	"kit_pluck": -12.0, "kit_chime": -12.0, "kit_gong": -11.0, "kit_oh": -11.0, "kit_gasp": -12.0,
	"kit_caw": -12.0, "kit_whisper": -14.0, "kit_shutter": -12.0, "kit_tarp": -12.0, "kit_buzz": -12.0,
	"kit_jingle": -13.0, "kit_jingle_phone": -11.0, "kit_jingle_tv": -12.0, "kit_jingle_street": -12.0,
	"kit_jingle_tent": -13.0,
}

## The made-up jingle the places are heard with: a little ringtone-like run (not anyone's).
const JINGLE := [["E5", 0.5], ["G5", 0.5], ["C6", 0.5], ["B5", 0.25], ["G5", 0.25], ["A5", 1.0]]
const JINGLE_TEMPO := 150.0
## The gayageum's notes: a falling run in G's pentatonic (sol la do re mi), the last held.
const PLUCKS := [["D5", 0.5], ["B4", 0.5], ["A4", 0.5], ["G4", 0.5], ["D4", 1.5]]
const PLUCK_TEMPO := 120.0
## The phone's buzz: 200Hz, two 0.4-second pulses with 0.4 between (as phones do).
const BUZZ_HZ := 200.0
const BUZZ_PULSE := 0.4

## What each one should measure (tools/check_sounds.py checks the WAVs against it; the
## tests check some of it here): pitch (Hz, at a time), notes (their starts), pulses (on and
## off), the band a place leaves (Hz), and its length (seconds).
const EXPECT := {
	"kit_pluck": {"seconds": [2.5, 3.6], "pitch": [[0.05, 587.3]], "notes": [0.0, 0.25, 0.5, 0.75, 1.0]},
	"kit_chime": {"seconds": [1.5, 3.0], "pitch": [[0.05, 659.3], [1.2, 523.3]], "notes": [0.0, 0.6]},
	"kit_gong": {"seconds": [3.0, 4.5]},
	"kit_oh": {"seconds": [0.4, 0.7], "rising": true},
	"kit_gasp": {"seconds": [0.3, 0.6], "noisy": true},
	"kit_caw": {"seconds": [2.4, 3.4], "notes": [0.0, 0.75]},
	"kit_whisper": {"seconds": [1.5, 3.0], "noisy": true},
	"kit_shutter": {"seconds": [0.15, 0.4], "notes": [0.0, 0.09]},
	"kit_tarp": {"seconds": [0.3, 0.8]},
	"kit_buzz": {"seconds": [1.1, 1.4], "pitch": [[0.2, BUZZ_HZ]], "pulses": [BUZZ_PULSE, BUZZ_PULSE, 2]},
	"kit_jingle": {"seconds": [1.3, 2.2], "notes": [0.0, 0.2, 0.4, 0.6, 0.7, 0.8]},
	"kit_jingle_phone": {"seconds": [1.3, 2.2], "band": [450.0, 3400.0]},
	"kit_jingle_tv": {"seconds": [1.6, 2.8], "band": [140.0, 7000.0]},
	"kit_jingle_street": {"seconds": [2.5, 4.0], "band": [0.0, 1100.0]},
	"kit_jingle_tent": {"seconds": [1.6, 2.6]},
}


static func make(sound: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	match sound:
		"kit_pluck":  # a gayageum: plucked strings, bright, ringing on in the tent
			return Synth.in_tent(Synth.sequence(PLUCKS, PLUCK_TEMPO, func(hz, _secs): return Synth.pluck(hz, 1.6, rng, 0.6, 0.997)))
		"kit_chime":  # a quiz's ding-dong: two chimes, falling a third
			var dong := Synth.add(Synth.bell(659.3, 1.4, 2.0, 1.2, 2.2), Synth.bell(523.3, 1.6, 2.0, 1.2, 2.0), 0.6)
			return Synth.in_tent(dong)
		"kit_gong":  # a gong: low, clangy, a long ring
			return Synth.bell(110.0, 3.5, 1.4, 6.0, 1.1)
		"kit_oh":  # a surprised "oh?", rising
			return Synth.shaped(Synth.voice(0.5, 170.0, 290.0, "o", "o", rng, 0.08, 1.0, 0.01), [[0.0, 0.0], [0.04, 1.0], [0.35, 0.9], [0.5, 0.0]])
		"kit_gasp":  # a gasp: a sharp breath in, through an "a"
			return Synth.shaped(Synth.voice(0.4, 200.0, 200.0, "a", "eo", rng, 1.0, 1.1), [[0.0, 0.0], [0.06, 1.0], [0.25, 0.6], [0.4, 0.0]])
		"kit_caw":  # a crow's caw, twice, harsh, high in the formants
			var caw := Synth.shaped(Synth.voice(0.4, 560.0, 430.0, "a", "a", rng, 0.35, 1.4), [[0.0, 0.0], [0.02, 1.0], [0.3, 0.7], [0.4, 0.0]])
			caw = Synth.clip(caw, 3.0)
			return Synth.across_street(Synth.add(caw.duplicate(), caw, 0.75, 0.9))
		"kit_whisper":  # whispers: breath through changing vowels, in syllables
			var whisper := PackedFloat32Array()
			var at := 0.0
			var vowels := ["a", "i", "o", "eu", "e", "u", "a", "eo"]
			for i in vowels.size():
				var syllable := Synth.voice(rng.randf_range(0.12, 0.22), 200.0, 200.0, vowels[i], vowels[(i + 1) % vowels.size()], rng, 1.0, 1.1)
				syllable = Synth.shaped(syllable, [[0.0, 0.0], [0.03, 1.0], [Synth.length_of(syllable), 0.0]])
				whisper = Synth.add(whisper, syllable, at, rng.randf_range(0.5, 1.0))
				at += Synth.length_of(syllable) + (0.25 if i == 3 else rng.randf_range(0.02, 0.06))
			return Synth.in_tent(Synth.high(whisper, 600.0))
		"kit_shutter":  # a camera's shutter: the mirror up and down, two clicks with a tiny ring
			var click := Synth.shaped(Synth.noise_band(0.03, rng, 2000.0, 9000.0), [[0.0, 1.0], [0.03, 0.0]])
			click = Synth.add(click, Synth.scale(Synth.bell(3200.0, 0.05, 3.5, 1.0, 60.0), 0.4))
			var shutter := Synth.add(click.duplicate(), Synth.scale(click, 0.8), 0.09)
			shutter.resize(Synth.seconds(0.25))
			return shutter
		"kit_tarp":  # the tarp snapping taut: a crack of noise and a thump
			var snap := Synth.shaped(Synth.noise_band(0.12, rng, 200.0, 4000.0), [[0.0, 1.0], [0.01, 0.8], [0.12, 0.0]])
			var thump := Synth.shaped(Synth.sweep(120.0, 60.0, 0.15), [[0.0, 1.0], [0.15, 0.0]])
			return Synth.in_tent(Synth.add(snap, thump, 0.0, 0.7))
		"kit_buzz":  # a phone vibrating on the counter: two pulses, the wood rattling
			return Synth.motor(BUZZ_HZ, rng, 2, BUZZ_PULSE, BUZZ_PULSE, true)
		"kit_jingle", "kit_jingle_phone", "kit_jingle_tv", "kit_jingle_street", "kit_jingle_tent":
			var jingle := Synth.sequence(JINGLE, JINGLE_TEMPO, func(hz, secs): return Synth.bell(hz, secs + 0.3, 3.0, 1.5, 6.0))
			match sound:
				"kit_jingle_phone":
					return Synth.through_phone(jingle)
				"kit_jingle_tv":
					return Synth.on_tv(jingle)
				"kit_jingle_street":
					return Synth.across_street(jingle)
				"kit_jingle_tent":
					return Synth.in_tent(jingle)
			return jingle
	return PackedFloat32Array([0.0, 0.0])
