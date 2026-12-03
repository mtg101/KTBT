extends RefCounted
## The babble's syllables (voices stage 1: rules/voices.gd, played by sound/babble.gd): one for
## each vowel (Synth.VOWELS), a short voiced syllable at Voices.REFERENCE_HZ with a soft
## consonant's breath at its start, which each voice plays faster or slower to reach its own
## pitch. Each a recipe of the kit (synth.gd); Ambience.make makes them, found by name alone.

const Synth = preload("res://scripts/sound/synth.gd")
const Voices = preload("res://scripts/rules/voices.gd")

const SECONDS := 0.13  # a syllable at the reference pitch (a higher voice's is shorter)
## The syllables (the Voices slider), each one's loudness (dB) before the voice's and the camera's.
const SOUNDS := {"voice_a": -13.0, "voice_e": -13.0, "voice_i": -14.0, "voice_o": -13.0, "voice_u": -14.0, "voice_eo": -13.0, "voice_eu": -14.0}
## What each should measure (tools/check_sounds.py, as KitSounds.EXPECT): short, and at the
## reference pitch in its middle.
const EXPECT := {
	"voice_a": {"seconds": [0.1, 0.2], "pitch": [[0.06, Voices.REFERENCE_HZ]]},
	"voice_e": {"seconds": [0.1, 0.2], "pitch": [[0.06, Voices.REFERENCE_HZ]]},
	"voice_i": {"seconds": [0.1, 0.2], "pitch": [[0.06, Voices.REFERENCE_HZ]]},
	"voice_o": {"seconds": [0.1, 0.2], "pitch": [[0.06, Voices.REFERENCE_HZ]]},
	"voice_u": {"seconds": [0.1, 0.2], "pitch": [[0.06, Voices.REFERENCE_HZ]]},
	"voice_eo": {"seconds": [0.1, 0.2], "pitch": [[0.06, Voices.REFERENCE_HZ]]},
	"voice_eu": {"seconds": [0.1, 0.2], "pitch": [[0.06, Voices.REFERENCE_HZ]]},
}


## A syllable's sound for a vowel (Voices.VOWELS).
static func name_of(vowel: String) -> String:
	return "voice_" + vowel


static func make(sound: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	var vowel := sound.trim_prefix("voice_")
	# The voiced part: a little fall through the syllable (166 to 154 Hz: the reference in its middle),
	# a bit of breath, a voice a little smaller than a man's so a woman's (played faster) isn't squeaky.
	var voiced := Synth.voice(SECONDS, Voices.REFERENCE_HZ * 1.04, Voices.REFERENCE_HZ * 0.96, vowel, vowel, rng, 0.08, 1.08)
	voiced = Synth.shaped(voiced, [[0.0, 0.0], [0.018, 1.0], [0.08, 0.85], [SECONDS, 0.0]])
	# The consonant: a soft puff of breath as it starts (a "h" or "t", not any one letter).
	var puff := Synth.shaped(Synth.noise_band(0.02, rng, 1500.0, 4500.0), [[0.0, 0.0], [0.004, 1.0], [0.02, 0.0]])
	return Synth.normalized(Synth.add(voiced, puff, 0.0, 0.18), 0.9)
