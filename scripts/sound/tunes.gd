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

## Each tune: its title, its mood, what it is (sound/sound_list.gd's words), and its level (dB) on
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
	"mars": {"title": "Mars, from The Planets", "mood": "showdown", "level": -2.0,  # (as loud as the others by its rms: about -18.4dB made)
		"about": "Mars, the Bringer of War, from Holst's The Planets (1914 to 1916): its five-beat drumming on G, struck on the strings with the wood of the bow, the timpani and harps, then the theme on low horns and bassoons climbing to a D-flat chord that clashes with the G under it: the bill fight, a rival walking in."},
	"saeya_saeya": {"title": "Saeya saeya (Blue Bird)", "mood": "sad", "level": -9.5,
		"about": "Saeya saeya, the Blue Bird folk song from the Donghak uprising (1894), sung as a lullaby: three notes, the middle line a fifth higher, on a bamboo flute over a plucked zither: a confession, a sad goodbye."},
	"bumblebee": {"title": "Flight of the Bumblebee", "mood": "rush", "level": -7.5,
		"about": "Flight of the Bumblebee (Rimsky-Korsakov, 1900), buzzing chromatic sixteenths on a fiddle over plucked chords: the cat's theft, a kitchen panic, a rush."},
	"nocturne": {"title": "Chopin's Nocturne in E-flat", "mood": "late night", "level": -5.5,
		"about": "Chopin's Nocturne in E-flat, Op. 9 No. 2 (1830 to 1832), its singing melody on a soft piano over the left hand's rocking broken chords: the 2am lull, the bar emptying out."},
	"lullaby": {"title": "Brahms' Lullaby", "mood": "lullaby", "level": -6.5,
		"about": "Brahms' Lullaby (Wiegenlied, 1868), on a music box over a gently plucked harp, the octave leap into its second half: someone dozing face-down on the counter."},
	"spring": {"title": "Spring, from Vivaldi's Four Seasons", "mood": "bright", "level": -4.5,  # (as loud as the others by its rms: -15.9dB made)
		"about": "Spring, the first movement of Vivaldi's The Four Seasons (published 1725): its opening ritornello on violins over a plucked continuo, the first phrase played out and echoed softly, as the score has it: a pair hitting it off, a sunny mood."},
	"danse_macabre": {"title": "Danse macabre", "mood": "tense", "level": -3.5,  # (as loud as the others by its rms: -17.0dB made)
		"about": "Danse macabre (Saint-Saëns, 1874): midnight striking on a harp, Death tuning his fiddle (its top string down to E-flat, a tritone against the open A), then the waltz on a dry staccato fiddle over plucked strings, low and then an octave up: a standoff, a secret about to come out."},
	"doraji": {"title": "Doraji taryeong (Bellflower)", "mood": "warm", "level": -2.0,  # (as loud as the others by its rms: -18.5dB made)
		"about": "Doraji taryeong, the bellflower folk song from Eunyul in Hwanghae Province (traditional: no known composer), its two verses and its eheyo refrain on a plucked gayageum with a soft flute over a low drone: a cosy moment, a regular back."},
	"william_tell": {"title": "The William Tell overture's finale", "mood": "triumphant", "level": -5.0,  # (as loud as the others by its rms: -15.2dB made)
		"about": "The finale of Rossini's William Tell overture (1829): the trumpet call, the galloping, then the galop on brass over a galloping bass, low and then an octave up: a win, the ratings' peak."},
	"fate": {"title": "Beethoven's Fifth", "mood": "shock", "level": -4.5,
		"about": "The opening of Beethoven's Fifth Symphony (1808): da-da-da-DUM on the strings in unison, held, and again a step down, then passed up through the strings and slammed out again with the timpani: a bombshell, the truth coming out."},
	"fur_elise": {"title": "Für Elise", "mood": "wistful", "level": -7.0,
		"about": "Für Elise (Beethoven's Bagatelle in A minor, about 1810): its rocking E and D-sharp and the phrase falling to A, twice, on a soft piano over the left hand's broken chords: an old flame, thinking back."},
	"nachtmusik": {"title": "Eine kleine Nachtmusik", "mood": "posh", "level": -6.0,
		"about": "The opening of Mozart's Eine kleine Nachtmusik (1787): the rocket up the G chord and its answer on D, on bright strings: someone rich walking in, putting on airs."},
	"bridal_chorus": {"title": "The Bridal Chorus", "mood": "romance", "level": -7.0,
		"about": "The Bridal Chorus from Wagner's Lohengrin (1850), \"Here comes the bride\": its two phrases on a soft organ over held strings, a last chord: a proposal, a couple everyone's rooting for."},
	"turkish_march": {"title": "The Turkish March", "mood": "comic", "level": -1.0,
		"about": "Mozart's Rondo alla turca (the Turkish March, from his Sonata K. 331, 1784): the turning sixteenths climbing, on a bright harpsichord-like pluck over an oom-pah bass: a comic scramble, someone making a fool of themselves."},
	"miryang_arirang": {"title": "Miryang Arirang", "mood": "cheeky", "level": -3.0,
		"about": "Miryang Arirang, the quick Arirang from Miryang in Gyeongsang Province (traditional: no known composer), its \"nal jom boso\" (look at me!) and the refrain, on a plucked gayageum over the janggu's lilting three and a low drone: someone showing off, hamming it up."},
	"jindo_arirang": {"title": "Jindo Arirang", "mood": "sing-along", "level": -4.5,
		"about": "Jindo Arirang, from Jindo island in South Jeolla (traditional: no known composer), its refrain that everyone joins in, on a bamboo flute over a plucked gayageum and the janggu, twice through, the gayageum louder the second time: the whole counter singing along."},
	"ganggangsullae": {"title": "Ganggang-sullae", "mood": "together", "level": -7.5,
		"about": "Ganggang-sullae, the full-moon circle dance from the southwest coast, sung at Chuseok (traditional: no known composer): the chorus answering \"ganggang-sullae\" to the flute's calls over a drum, twice through, the second time faster, as the circle speeds up: everyone together, a happy close."},
}

## What each should measure as a WAV (tools/check_sounds.py, as KitSounds.EXPECT).
const EXPECT := {
	"happy_birthday": {"seconds": [13.0, 15.5]},
	"can_can": {"seconds": [12.5, 14.5]},
	"mountain_king": {"seconds": [14.5, 17.0]},
	"canon": {"seconds": [25.5, 28.5]},
	"mars": {"seconds": [20.5, 23.0], "notes": [0.0, 0.132, 0.263, 0.395, 0.789, 1.184, 1.382, 1.579]},
	"saeya_saeya": {"seconds": [31.0, 34.0]},
	"bumblebee": {"seconds": [12.5, 15.5]},
	"nocturne": {"seconds": [24.0, 27.5]},
	"lullaby": {"seconds": [38.5, 41.5]},
	"spring": {"seconds": [23.0, 26.0]},
	"danse_macabre": {"seconds": [26.5, 29.5]},
	"doraji": {"seconds": [40.0, 43.0]},
	"william_tell": {"seconds": [24.0, 27.0]},
	"fate": {"seconds": [8.0, 11.0], "notes": [0.14, 0.28, 0.42]},
	"fur_elise": {"seconds": [9.5, 13.0]},
	"nachtmusik": {"seconds": [7.5, 10.5]},
	"bridal_chorus": {"seconds": [10.0, 13.5]},
	"turkish_march": {"seconds": [8.5, 11.5]},
	"miryang_arirang": {"seconds": [27.0, 31.0]},
	"jindo_arirang": {"seconds": [32.0, 36.0]},
	"ganggangsullae": {"seconds": [38.0, 44.0]},
}

## Miryang Arirang in E minor (9/8), in quarters at 156, from its MIDI and score (in music/):
## sixteen bars, "nal jom boso" (E5 D5 E5 D5) to the refrain and back.
const MIRYANG_TEMPO := 156.0
const MIRYANG := [
	["E4", 1.0], ["E5", 0.5], ["D5", 0.5], ["E5", 0.5], ["D5", 0.5], ["B4", 1.5],
	["E5", 1.0], ["E5", 0.5], ["D5", 0.5], ["E5", 0.5], ["D5", 0.5], ["B4", 1.5],
	["E5", 1.0], ["E5", 0.5], ["D5", 0.5], ["E5", 0.5], ["D5", 0.5], ["B4", 0.5], ["A4", 0.5], ["B4", 0.5],
	["E5", 1.5], ["E5", 0.5], ["F#5", 0.5], ["E5", 0.5], ["B4", 1.5],
	["B4", 0.5], ["B4", 1.0], ["A4", 1.0], ["G4", 0.5], ["E4", 0.5], ["G4", 1.0],
	["B4", 0.5], ["B4", 1.0], ["A4", 1.0], ["D5", 0.5], ["B4", 0.5], ["A4", 1.0],
	["G4", 1.5], ["G4", 0.5], ["A4", 0.5], ["G4", 0.5], ["E4", 0.5], ["D4", 1.0],
	["E4", 1.5], ["E4", 1.0], ["G4", 0.5], ["E4", 1.5],
	["E4", 1.0], ["G4", 0.5], ["E4", 1.0], ["G4", 0.5], ["E4", 1.5],
	["E4", 1.0], ["G4", 0.5], ["E4", 1.0], ["G4", 0.5], ["E4", 1.5],
	["E5", 0.5], ["E5", 1.0], ["D5", 0.5], ["E5", 0.5], ["D5", 0.5], ["B4", 0.5], ["A4", 0.5], ["B4", 0.5],
	["E5", 1.5], ["E5", 0.5], ["F#5", 0.5], ["E5", 0.5], ["B4", 1.5],
	["B4", 0.5], ["B4", 1.0], ["A4", 1.0], ["G4", 0.5], ["E4", 0.5], ["G4", 1.0],
	["B4", 0.5], ["B4", 1.0], ["A4", 1.0], ["D5", 0.5], ["B4", 1.0], ["A4", 0.5],
	["G4", 1.5], ["G4", 0.5], ["A4", 0.5], ["G4", 0.5], ["E4", 0.5], ["D4", 1.0],
	["E4", 1.5], ["E4", 1.0], ["G4", 0.5], ["E4", 1.5],
]
## The score's chord a bar (E minor or D), as the drone under it.
const MIRYANG_BARS := ["E", "E", "E", "D", "E", "E", "D", "E", "E", "E", "E", "D", "E", "E", "D", "E"]
const ARIRANG_DRONES := {"E": ["E2", "B2"], "D": ["D2", "A2"], "G": ["G2", "D3"], "F": ["F2", "C3"]}
## Jindo Arirang's refrain in G minor (9/8), in quarters at 132, from its MIDI and score: eight bars.
const JINDO_TEMPO := 132.0
const JINDO := [
	["D4", 1.0], ["G4", 0.5], ["D4", 1.0], ["G4", 0.5], ["G4", 1.5],
	["D4", 1.0], ["G4", 0.5], ["D4", 1.0], ["G4", 0.5], ["G4", 1.5],
	["G4", 0.5], ["G4", 1.0], ["G4", 0.5], ["Bb4", 0.5], ["A4", 0.5], ["Bb4", 0.5], ["A4", 1.0],
	["G4", 2.5], ["D5", 0.5], ["Bb4", 0.5], ["D5", 1.0],
	["D4", 2.5], ["G4", 0.5], ["G4", 1.5],
	["G4", 1.5], ["G4", 1.5], ["Bb4", 0.5], ["A4", 1.0],
	["G4", 1.0], ["Bb4", 0.5], ["D5", 0.5], ["Bb4", 0.5], ["G4", 0.5], ["D4", 1.5],
	["G4", 1.5], ["G4", 3.0],
]
## Ganggang-sullae in F minor (12/8), in quarters, read from a score (the traditional melody):
## six bars, the chorus's "ganggang-sullae" (bars 1, 2, 4, 6) answering the leader's calls (3, 5).
## Twice through, the second time faster, as the circle speeds up.
const GANGGANG_TEMPOS := [96.0, 132.0]
const GANGGANG_ANSWER := [["C4", 1.5], ["C4", 0.5], ["F4", 1.0], ["Ab4", 0.25], ["G4", 0.25], ["F4", 1.0], ["F4", 1.5]]
const GANGGANG_CALLS := [
	[["Ab4", 0.5], ["F4", 1.0], ["Ab4", 0.5], ["F4", 1.0], ["C4", 0.5], ["C4", 0.75], ["Ab4", 0.25], ["Ab4", 0.5], ["F4", 1.0]],
	[["F4", 1.0], ["Ab4", 0.5], ["C5", 0.5], ["Ab4", 0.5], ["G4", 0.5], ["F4", 0.5], ["F4", 0.75], ["Ab4", 0.25], ["Ab4", 0.5], ["F4", 1.0]],
]
## Who sings each bar: "answer" (the chorus) or the call's number.
const GANGGANG_BARS := ["answer", "answer", 0, "answer", 1, "answer"]
const GANGGANG_VOWELS := ["a", "a", "u", "u", "e", "e", "e"]  # (gang - gang - sul - lae, sung)

## Beethoven's Fifth, the opening, in C minor (2/4, Allegro con brio), in eighths at 216 a
## quarter: the motif, held (the fermata), a step down and held longer; then passed up (the
## second violins, the violas, the first violins); then the motif again, the orchestra's chord.
const FATE_TEMPO := 216.0
const FATE := [
	["-", 0.5], ["G4", 0.5], ["G4", 0.5], ["G4", 0.5], ["Eb4", 4.0],
	["-", 0.5], ["F4", 0.5], ["F4", 0.5], ["F4", 0.5], ["D4", 5.0],
	["-", 0.5], ["G4", 0.5], ["G4", 0.5], ["G4", 0.5], ["Eb4", 1.0],
	["-", 0.5], ["Ab4", 0.5], ["Ab4", 0.5], ["Ab4", 0.5], ["G4", 1.0],
	["-", 0.5], ["Eb5", 0.5], ["Eb5", 0.5], ["Eb5", 0.5], ["C5", 2.0],
	["-", 0.5], ["G4", 0.5], ["G4", 0.5], ["G4", 0.5], [["C4", "Eb4", "G4", "C5"], 4.0],
]
## Für Elise, in A minor (3/8, poco moto), in sixteenths at 300 a minute: the pickup, then the
## first phrase twice (its second ending falling home to A).
const ELISE_TEMPO := 300.0
const ELISE := [
	["E5", 1.0], ["D#5", 1.0],
	["E5", 1.0], ["D#5", 1.0], ["E5", 1.0], ["B4", 1.0], ["D5", 1.0], ["C5", 1.0],
	["A4", 2.0], ["-", 1.0], ["C4", 1.0], ["E4", 1.0], ["A4", 1.0],
	["B4", 2.0], ["-", 1.0], ["E4", 1.0], ["G#4", 1.0], ["B4", 1.0],
	["C5", 2.0], ["-", 1.0], ["E4", 1.0], ["E5", 1.0], ["D#5", 1.0],
	["E5", 1.0], ["D#5", 1.0], ["E5", 1.0], ["B4", 1.0], ["D5", 1.0], ["C5", 1.0],
	["A4", 2.0], ["-", 1.0], ["C4", 1.0], ["E4", 1.0], ["A4", 1.0],
	["B4", 2.0], ["-", 1.0], ["E4", 1.0], ["C5", 1.0], ["B4", 1.0],
	["A4", 6.0],
]
## The left hand under it: a bar of three sixteenths up from the bass, a bar each (A minor, E, A minor...).
const ELISE_LEFT := [["-", 2.0], ["-", 6.0], ["A2", 1.0], ["E3", 1.0], ["A3", 1.0], ["-", 3.0], ["E2", 1.0], ["E3", 1.0], ["G#3", 1.0], ["-", 3.0],
	["A2", 1.0], ["E3", 1.0], ["A3", 1.0], ["-", 3.0], ["-", 6.0], ["A2", 1.0], ["E3", 1.0], ["A3", 1.0], ["-", 3.0], ["E2", 1.0], ["E3", 1.0], ["G#3", 1.0], ["-", 3.0],
	[["A2", "E3", "A3"], 6.0]]
## Eine kleine Nachtmusik, the opening, in G (4/4, Allegro), in quarters at 140: the rocket up
## the G chord and its answer on D, and the last chord.
const NACHT_TEMPO := 140.0
const NACHT := [
	["G4", 1.0], ["-", 0.5], ["D4", 0.5], ["G4", 1.0], ["-", 0.5], ["D4", 0.5],
	["G4", 0.5], ["D4", 0.5], ["G4", 0.5], ["B4", 0.5], ["D5", 1.0], ["-", 1.0],
	["C5", 1.0], ["-", 0.5], ["A4", 0.5], ["C5", 1.0], ["-", 0.5], ["A4", 0.5],
	["C5", 0.5], ["A4", 0.5], ["F#4", 0.5], ["A4", 0.5], ["D4", 1.0], ["-", 1.0],
	[["G3", "B3", "D4", "G4"], 2.0],
]
const NACHT_BASS := [["G2", 4.0], ["G2", 4.0], ["D2", 4.0], ["D2", 4.0], ["G2", 2.0]]
## The Bridal Chorus ("Here comes the bride"), in F (4/4), at 66: its two phrases and the chord.
const BRIDAL_TEMPO := 66.0
const BRIDAL := [
	["C4", 1.0], ["F4", 0.75], ["F4", 0.25], ["F4", 2.0],
	["C4", 1.0], ["G4", 0.75], ["E4", 0.25], ["F4", 2.0],
	[["F3", "A3", "C4", "F4"], 3.0],
]
const BRIDAL_CHORDS := [[["F2", "C3", "A3"], 4.0], [["C3", "E3", "Bb3"], 2.0], [["F2", "C3", "A3"], 2.0], [["F2", "C3"], 3.0]]
## The Turkish March (Rondo alla turca), in A minor (2/4, Allegretto), in quarters at 120: the
## turn up from B, from D, from F, the run, the high C, the falling turns home to E.
const TURKISH_TEMPO := 120.0
const TURKISH := [
	["B4", 0.25], ["A4", 0.25], ["G#4", 0.25], ["A4", 0.25],
	["C5", 0.5], ["-", 0.5], ["D5", 0.25], ["C5", 0.25], ["B4", 0.25], ["C5", 0.25],
	["E5", 0.5], ["-", 0.5], ["F5", 0.25], ["E5", 0.25], ["D#5", 0.25], ["E5", 0.25],
	["B5", 0.25], ["A5", 0.25], ["G#5", 0.25], ["A5", 0.25], ["B5", 0.25], ["A5", 0.25], ["G#5", 0.25], ["A5", 0.25],
	["C6", 1.0], ["A5", 0.5], ["C6", 0.5],
	["B5", 0.5], ["A5", 0.5], ["G5", 0.5], ["A5", 0.5],
	["B5", 0.5], ["A5", 0.5], ["G5", 0.5], ["A5", 0.5],
	["B5", 0.5], ["A5", 0.5], ["G5", 0.5], ["F#5", 0.5],
	["E5", 1.0], ["-", 1.0],
]
## Its oom-pah bass, a bar (two beats) each after the pickup: the root, then the chord.
const TURKISH_BASS := ["A2", "A2", "A2", "A2", "A2", "E2", "E2", "E2"]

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

## Mars in 5/4, quarters at the tempo, from a full score's MIDI (29 Nov; Holst's notes):
## the drumming (a triplet, two quarters, two eighths, a quarter, all on G) on col legno
## strings, the timpani and two harps (low and high G together), every stroke of it, as
## the score has it, louder bar by bar (MARS_LEVELS: ten bars); two bars of it alone, then
## the theme on low horns and bassoons, its second time through: G held to D, then climbing
## in short steps (D-flat to A-flat, G to D, D-flat to E-flat, D to G) to the D-flat chord
## held over the G drumming, the clash; one last hit.
const MARS_TEMPO := 152.0
const MARS_RHYTHM := [1.0 / 3.0, 1.0 / 3.0, 1.0 / 3.0, 1.0, 1.0, 0.5, 0.5, 1.0]
const MARS_LEVELS := [0.5, 0.55, 0.6, 0.62, 0.66, 0.74, 0.84, 0.94, 1.0, 1.0]
const MARS_THEME := [["-", 10.0], [["G2", "G3"], 8.0, 0.75], [["D3", "D4"], 2.0, 0.8],
	[["Db3", "Db4"], 3.0, 0.8], [["Ab2", "Eb3", "Ab3"], 2.0, 0.85], [["G2", "D3", "G3"], 3.0, 0.85], [["D3", "G3", "D4"], 2.0, 0.9],
	[["Db3", "G3", "Db4"], 3.0, 0.9], [["Eb3", "Ab3", "Eb4"], 2.0, 0.95], [["D3", "G3", "D4"], 3.0, 0.95], [["G3", "D4", "G4"], 2.0, 1.0],
	[["F3", "Ab3", "Db4", "F4", "Ab4", "Db5"], 11.0, 1.4]]  # (the chord's six notes share its level: 1.4 keeps it as loud as the climb)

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

## Chopin's Nocturne in E-flat in 12/8, in eighths: the pickup, then its first phrase of four
## bars (the third and fourth simplified a little), closing on E-flat rather than going on.
const NOCTURNE_TEMPO := 120.0
const NOCTURNE := [
	["Bb4", 1.0],
	["G5", 4.0], ["F5", 1.0], ["G5", 1.0], ["F5", 3.0], ["Eb5", 2.0], ["Bb4", 1.0],
	["G5", 2.0], ["C5", 1.0], ["C6", 2.0], ["G5", 1.0], ["Bb5", 3.0], ["Ab5", 2.0], ["G5", 1.0],
	["F5", 3.0], ["G5", 2.0], ["D5", 1.0], ["Eb5", 3.0], ["C5", 3.0],
	["Bb4", 2.0], ["D5", 1.0], ["Eb5", 9.0],
]
## The left hand under each half bar (six eighths, two beats of three): [bass, chord]; each
## beat the bass, then the chord twice. The last half bar's chord is held instead.
const NOCTURNE_HALVES := [
	["Eb2", ["G3", "Bb3", "Eb4"]], ["Eb2", ["G3", "Bb3", "Eb4"]],
	["Eb2", ["G3", "Db4", "Eb4"]], ["Ab2", ["Ab3", "C4", "Eb4"]],
	["Bb2", ["F3", "Ab3", "D4"]], ["Ab2", ["Ab3", "C4", "Eb4"]],
	["Bb2", ["F3", "Ab3", "D4"]], ["Eb2", ["G3", "Bb3", "Eb4"]],
]

## Brahms' Lullaby in C, 3/4, in quarters: the pickup, the first half's eight bars, then the
## second's (the octave leap up to C), ending on the low C.
const LULLABY_TEMPO := 80.0
const LULLABY := [
	["E4", 0.5], ["E4", 0.5],
	["G4", 1.5], ["E4", 0.5], ["E4", 1.0], ["G4", 2.0], ["E4", 0.5], ["E4", 0.5],
	["G4", 1.0], ["E4", 0.5], ["G4", 0.5], ["C5", 1.0], ["B4", 1.5], ["A4", 0.5], ["A4", 1.0],
	["G4", 2.0], ["D4", 0.5], ["E4", 0.5], ["F4", 1.0], ["D4", 1.0], ["D4", 0.5], ["E4", 0.5],
	["F4", 2.0], ["D4", 0.5], ["F4", 0.5], ["B4", 0.5], ["A4", 0.5], ["G4", 1.0], ["B4", 1.0],
	["C5", 2.0], ["C4", 0.5], ["C4", 0.5],
	["C5", 2.0], ["A4", 0.5], ["F4", 0.5], ["G4", 2.0], ["E4", 0.5], ["C4", 0.5],
	["F4", 1.0], ["G4", 1.0], ["A4", 1.0], ["G4", 2.0], ["C4", 0.5], ["C4", 0.5],
	["C5", 2.0], ["A4", 0.5], ["F4", 0.5], ["G4", 2.0], ["E4", 0.5], ["C4", 0.5],
	["F4", 1.0], ["E4", 1.0], ["D4", 1.0], ["C4", 3.0],
]
## Each bar's chord (after the pickup): [bass, the chord on beats two and three].
const LULLABY_BARS := [
	["C3", ["E3", "G3"]], ["C3", ["E3", "G3"]], ["C3", ["E3", "G3"]], ["G2", ["D3", "B3"]],
	["G2", ["D3", "B3"]], ["G2", ["F3", "B3"]], ["G2", ["F3", "B3"]], ["G2", ["F3", "B3"]],
	["C3", ["E3", "G3"]], ["F2", ["F3", "A3"]], ["C3", ["E3", "G3"]], ["F2", ["F3", "A3"]],
	["C3", ["E3", "G3"]], ["F2", ["F3", "A3"]], ["C3", ["E3", "G3"]], ["G2", ["F3", "B3"]],
	["C3", ["E3", "G3"]],
]

## Spring (Vivaldi) in E, 4/4, in quarters: the opening ritornello's first phrase (the pickup E,
## then G#-G#-G#-F#-E up to B, twice, and down to F#), played out and then echoed softly (the
## score's forte and piano), then its second phrase (up to C#, twice; down from E to the trill on
## F# and the last E). From a letter-notes transcription; the rhythms are the ritornello's.
const SPRING_TEMPO := 104.0
const SPRING_PHRASE := [
	["E5", 0.5],
	["G#5", 0.5], ["G#5", 0.5], ["G#5", 0.5], ["F#5", 0.25], ["E5", 0.25], ["B5", 1.5], ["B5", 0.25], ["A5", 0.25],
	["G#5", 0.5], ["G#5", 0.5], ["G#5", 0.5], ["F#5", 0.25], ["E5", 0.25], ["B5", 1.5], ["B5", 0.25], ["A5", 0.25],
	["G#5", 0.5], ["A5", 0.25], ["B5", 0.25], ["A5", 0.5], ["G#5", 0.5], ["F#5", 1.0],
]
const SPRING_ECHO := 0.45  # (the echo's level: the score's piano)
const SPRING_SECOND := [
	["E5", 0.5], ["B5", 0.5], ["A5", 0.5], ["G#5", 0.5], ["A5", 0.5], ["B5", 0.5], ["C#6", 0.5], ["B5", 0.5],
	["E5", 0.5], ["B5", 0.5], ["A5", 0.5], ["G#5", 0.5], ["A5", 0.5], ["B5", 0.5], ["C#6", 1.0],
	["B5", 0.5], ["E6", 0.5], ["C#6", 0.5], ["B5", 0.5], ["A5", 1.0], ["G#5", 1.0],
	["F#5", 0.25], ["E5", 0.25], ["F#5", 0.25], ["E5", 0.25], ["F#5", 0.25], ["E5", 0.25], ["F#5", 0.5], ["E5", 2.0],
]
## The continuo under each bar (after the first pickup), a quarter each, played as two plucked
## eighths: the phrase's three bars, the echo's three, the second phrase's four.
const SPRING_BASS := [
	["E3", "E3", "E3", "E3"], ["E3", "E3", "E3", "E3"], ["E3", "E3", "B2", "B2"],
	["E3", "E3", "E3", "E3"], ["E3", "E3", "E3", "E3"], ["E3", "E3", "B2", "B2"],
	["E3", "E3", "A2", "E3"], ["E3", "E3", "A2", "A2"], ["E3", "A2", "A2", "E3"], ["B2", "B2", "B2", "E3"],
]

## Danse macabre (Saint-Saëns) in G minor, 3/4, in quarters, read from a piano reduction of the
## tone poem: midnight striking (four of its twelve D's), Death tuning his fiddle (the
## tritone A-E-flat against the open D-A, bars 25 to 28), then the waltz (bars 33 to 49): the
## G-minor phrase and the A-flat one, then both an octave up, ending on a G-minor chord.
const DANSE_TEMPO := 168.0
const DANSE_STRIKES := 4
const DANSE_TUNING := [
	[["A4", "Eb5"], 3.0], [["D4", "A4"], 3.0],
	[["A4", "Eb5"], 2.0], [["A4", "Eb5"], 1.0], [["D4", "A4"], 2.0], [["D4", "A4"], 1.0],
]
## The waltz's first eight bars (its first beat in bar 33 the G-minor chord), played low and
## then an octave up (the second time from G4 into G5: see danse_notes()).
const DANSE_WALTZ := [
	["G4", 1.0], ["G4", 0.5], ["Bb4", 0.5], ["G4", 0.5], ["A4", 0.5],
	["Bb4", 1.0], ["A4", 0.5], ["Bb4", 0.5], ["G4", 0.5], ["Bb4", 0.5],
	["A4", 0.5], ["G4", 0.5], ["G4", 0.5], ["Bb4", 0.5], ["G4", 0.5], ["A4", 0.5],
	["Bb4", 1.0], ["A4", 0.5], ["Bb4", 0.5], ["G4", 0.5], ["Bb4", 0.5],
	["Ab4", 0.5], ["-", 0.5], ["Ab4", 0.5], ["C5", 0.5], ["Ab4", 0.5], ["Bb4", 0.5],
	["C5", 1.0], ["Bb4", 0.5], ["C5", 0.5], ["Ab4", 0.5], ["C5", 0.5],
	["Bb4", 0.5], ["Ab4", 0.5], ["Ab4", 0.5], ["C5", 0.5], ["Ab4", 0.5], ["Bb4", 0.5],
	["C5", 1.0], ["Ab4", 0.5], ["C5", 0.5], ["Bb4", 0.5], ["Ab4", 0.5],
]
const DANSE_END := [["G4", "Bb4", "D5", "G5"], 3.0]
## The waltz's oom-pah-pah under each of its eight bars: [bass, beat two's chord, beat three's]
## (the A-flat bars' third chord with an A natural, as the score has it).
const DANSE_BARS := [
	["G2", ["Bb3", "D4"], ["Bb3", "D4"]], ["G2", ["Bb3", "D4"], ["Bb3", "D4"]],
	["G2", ["Bb3", "D4"], ["Bb3", "D4"]], ["G2", ["Bb3", "D4"], ["Bb3", "D4"]],
	["F2", ["Ab3", "C4", "Eb4"], ["A3", "C4", "Eb4"]], ["F2", ["Ab3", "C4", "Eb4"], ["A3", "C4", "Eb4"]],
	["F2", ["Ab3", "C4", "Eb4"], ["A3", "C4", "Eb4"]], ["F2", ["Ab3", "C4", "Eb4"], ["A3", "C4", "Eb4"]],
]

## Doraji taryeong in G, 3/4, in quarters, from a letter-perfect transcription (a flute solo,
## its MIDI read note for note): the first verse (eight bars, from B-B-B to the low D), the
## second (the same shape, B-B to the low D again), then the 에헤요 refrain (E-D-E-G-E-D twice,
## G-G-A, and the last G). Only G pentatonic's notes (D, E, G, A, B).
const DORAJI_TEMPO := 90.0
const DORAJI := [
	["B4", 1.0], ["B4", 1.0], ["B4", 1.0], ["B4", 1.5], ["A4", 0.5], ["G4", 1.0],
	["D5", 2.0], ["E5", 0.5], ["D5", 0.5], ["B4", 1.5], ["A4", 0.5], ["G4", 1.0],
	["A4", 0.5], ["B4", 0.5], ["B4", 2.0], ["A4", 0.5], ["B4", 0.5], ["A4", 0.5], ["G4", 0.5], ["E4", 0.5], ["D4", 0.5],
	["E4", 1.0], ["G4", 1.5], ["E4", 0.5], ["D4", 3.0],
	["B4", 1.0], ["B4", 2.0], ["B4", 1.0], ["B4", 1.0], ["A4", 0.5], ["B4", 0.5],
	["D5", 2.0], ["E5", 0.5], ["D5", 0.5], ["B4", 1.5], ["A4", 0.5], ["G4", 1.0],
	["A4", 0.5], ["B4", 0.5], ["B4", 0.5], ["B4", 0.5], ["B4", 1.0], ["A4", 0.5], ["B4", 0.5], ["A4", 0.5], ["G4", 0.5], ["E4", 0.5], ["D4", 0.5],
	["E4", 1.0], ["G4", 1.5], ["E4", 0.5], ["D4", 3.0],
	["E4", 0.5], ["D4", 0.5], ["E4", 0.5], ["G4", 0.5], ["E4", 0.5], ["D4", 0.5],
	["E4", 0.5], ["D4", 0.5], ["E4", 0.5], ["G4", 0.5], ["E4", 0.5], ["D4", 0.5],
	["G4", 1.0], ["G4", 1.5], ["A4", 0.5], ["G4", 3.0],
]

## The William Tell overture's finale (Rossini) in E, 4/4, in quarters, read from a piano
## reduction: the trumpet call twice (bars 1 and 2), the galloping B's (bars 6 to 8, the last
## held, then the galop's pickup), then the galop (bars 10 to 17), low and then an octave up,
## and the last E chord.
const TELL_TEMPO := 160.0
const TELL_CALL := [
	["B4", 1.5], ["B4", 0.25], ["B4", 0.25], ["B4", 1.5], ["B4", 0.25], ["B4", 0.25],
	["B4", 0.5], ["G#4", 0.5], ["E4", 0.5], ["G#4", 0.5], ["B4", 0.5], ["G#4", 0.5], ["B4", 0.5], ["E5", 0.5],
]
const TELL_GALLOP := [["B4", 0.5], ["B4", 0.25], ["B4", 0.25], ["B4", 0.5], ["B4", 0.5]]  # (half a bar)
const TELL_HOLD := [["B4", 2.0], ["-", 1.5], ["B3", 0.25], ["B3", 0.25]]
## The galop's four bars, low (the second time an octave up: see tell_notes()).
const TELL_GALOP := [
	["B3", 0.5], ["B3", 0.25], ["B3", 0.25], ["B3", 0.5], ["B3", 0.25], ["B3", 0.25], ["E4", 0.5], ["F#4", 0.5], ["G#4", 0.5], ["B3", 0.25], ["B3", 0.25],
	["B3", 0.5], ["B3", 0.25], ["B3", 0.25], ["E4", 0.5], ["G#4", 0.25], ["G#4", 0.25], ["F#4", 0.5], ["D#4", 0.5], ["B3", 0.5], ["B3", 0.25], ["B3", 0.25],
	["B3", 0.5], ["B3", 0.25], ["B3", 0.25], ["B3", 0.5], ["B3", 0.25], ["B3", 0.25], ["E4", 0.5], ["F#4", 0.5], ["G#4", 0.5], ["E4", 0.25], ["G#4", 0.25],
	["B4", 1.25], ["A4", 0.25], ["G#4", 0.25], ["F#4", 0.25], ["E4", 0.5], ["G#4", 0.5], ["E4", 0.5], ["B3", 0.25], ["B3", 0.25],
]
const TELL_END := [["E4", "G#4", "B4", "E5"], 4.0]  # (a whole bar, ringing)
## The galloping bass under the galop, a chord each half bar (E or B), as low-high eighths.
const TELL_HALVES := ["E", "E", "E", "B", "E", "E", "B", "E"]
const TELL_CHORDS := {"E": ["E2", "B2"], "B": ["B1", "F#2"]}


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
		"nocturne":
			out = _nocturne()
		"lullaby":
			out = _lullaby(rng)
		"spring":
			out = _spring(rng)
		"danse_macabre":
			out = _danse_macabre(rng)
		"william_tell":
			out = _william_tell(rng)
		"doraji":
			out = _doraji(rng)
		"fate":
			out = _fate(rng)
		"fur_elise":
			out = _fur_elise()
		"nachtmusik":
			out = _nachtmusik()
		"bridal_chorus":
			out = _bridal_chorus()
		"turkish_march":
			out = _turkish_march(rng)
		"miryang_arirang":
			out = _miryang(rng)
		"jindo_arirang":
			out = _jindo(rng)
		"ganggangsullae":
			out = _ganggang(rng)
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
			return beats(MARS_THEME) * 60.0 / MARS_TEMPO
		"saeya_saeya":
			return beats(SAEYA) * 60.0 / SAEYA_TEMPO
		"bumblebee":
			return beats(_bee_notes()) * 60.0 / BEE_TEMPO
		"nocturne":
			return beats(NOCTURNE) * 60.0 / NOCTURNE_TEMPO
		"lullaby":
			return beats(LULLABY) * 60.0 / LULLABY_TEMPO
		"spring":
			return beats(spring_notes()) * 60.0 / SPRING_TEMPO
		"danse_macabre":
			return beats(danse_notes()) * 60.0 / DANSE_TEMPO
		"william_tell":
			return beats(tell_notes()) * 60.0 / TELL_TEMPO
		"doraji":
			return beats(DORAJI) * 60.0 / DORAJI_TEMPO
		"fate":
			return beats(FATE) * 60.0 / FATE_TEMPO
		"fur_elise":
			return beats(ELISE) * 60.0 / ELISE_TEMPO
		"nachtmusik":
			return beats(NACHT) * 60.0 / NACHT_TEMPO
		"bridal_chorus":
			return beats(BRIDAL) * 60.0 / BRIDAL_TEMPO
		"turkish_march":
			return beats(TURKISH) * 60.0 / TURKISH_TEMPO
		"miryang_arirang":
			return beats(MIRYANG) * 60.0 / MIRYANG_TEMPO
		"jindo_arirang":
			return 2.0 * beats(JINDO) * 60.0 / JINDO_TEMPO
		"ganggangsullae":
			var lap := beats(ganggang_notes())
			return lap * 60.0 / float(GANGGANG_TEMPOS[0]) + lap * 60.0 / float(GANGGANG_TEMPOS[1])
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
	var strings := []
	var timps := []
	var harps := []
	for loudness in MARS_LEVELS:
		for each in MARS_RHYTHM:
			strings.append([["G1", "G2", "G3"], each, loudness])
			timps.append(["G2", each, loudness])
			harps.append([["G1", "G2"], each, loudness])
	strings.append([["G1", "G2", "G3"], 1.0, 1.0])  # (the last hit)
	timps.append(["G2", 1.0, 1.0])
	harps.append([["G1", "G2"], 1.0, 1.0])
	var out := Synth.scale(Synth.sequence(strings, MARS_TEMPO, func(hz, secs): return _col_legno(hz, secs, rng)), 0.7)
	out = Synth.add(out, Synth.sequence(timps, MARS_TEMPO, func(hz, secs): return _timp_stroke(hz, secs, rng)), 0.0, 0.22)
	out = Synth.add(out, Synth.sequence(harps, MARS_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.4, 1.2), rng, 0.45, 0.995)), 0.0, 0.4)
	out = Synth.add(out, Synth.sequence(MARS_THEME, MARS_TEMPO, func(hz, secs): return _horn(hz, secs)), 0.0, 1.2)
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


static func _nocturne() -> PackedFloat32Array:
	var melody := Synth.sequence(NOCTURNE, NOCTURNE_TEMPO, func(hz, secs): return _piano(hz, secs, 2.4 if secs < 2.0 else 4.0))  # (the last E-flat rings on)
	var left := [["-", 1.0]]  # (the pickup)
	for half in NOCTURNE_HALVES.slice(0, NOCTURNE_HALVES.size() - 1):
		for _beat in 2:
			left.append([half[0], 1.0])
			left.append([half[1], 1.0, 0.55])
			left.append([half[1], 1.0, 0.5])
	left.append([["Eb2", "Bb2", "G3", "Eb4"], 6.0])  # (the last half bar: the chord held under the melody's E-flat)
	var under := Synth.low(Synth.sequence(left, NOCTURNE_TEMPO, func(hz, secs): return _piano(hz, secs, 1.0 if secs < 1.0 else 3.0)), 2200.0)  # (the last chord too)
	var out := Synth.add(Synth.scale(melody, 0.6), under, 0.0, 0.4)
	return Synth.reverb(out, 0.65, 0.22)


static func _lullaby(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var box := Synth.sequence(LULLABY, LULLABY_TEMPO, func(hz, secs): return _music_box(hz, secs))
	var under := [["-", 1.0]]  # (the pickup)
	for bar in LULLABY_BARS.slice(0, LULLABY_BARS.size() - 1):
		under.append([bar[0], 1.0])
		under.append([bar[1], 1.0, 0.5])
		under.append([bar[1], 1.0, 0.45])
	under.append([LULLABY_BARS[LULLABY_BARS.size() - 1][0], 3.0])  # (the last bar: its C, ringing)
	var harp := Synth.sequence(under, LULLABY_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.8, 2.0), rng, 0.3, 0.997))
	var out := Synth.add(Synth.scale(box, 0.55), harp, 0.0, 0.4)
	return Synth.reverb(out, 0.7, 0.25)


static func _spring(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var violins := Synth.low(Synth.sequence(spring_notes(), SPRING_TEMPO, func(hz, secs): return _violin(hz, secs)), 3200.0)  # (softened once, the whole line)
	var under := [["-", 0.5]]  # (the pickup)
	for bar in SPRING_BASS.size():
		var level := SPRING_ECHO + 0.1 if bar >= 3 and bar < 6 else 1.0
		for note in SPRING_BASS[bar]:
			under.append([note, 0.5, level])
			under.append([note, 0.5, level * 0.8])
	under[under.size() - 1] = ["E3", 1.0]  # (the last E, a beat under the melody's)
	var continuo := Synth.sequence(under, SPRING_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.4, 1.5), rng, 0.65, 0.994))
	var out := Synth.add(Synth.scale(violins, 0.55), continuo, 0.0, 0.45)
	return Synth.reverb(out, 0.45, 0.15)


## Spring's violins' notes: the first phrase, a rest, its echo (softly) with a rest to the bar's
## end, then the second phrase.
static func spring_notes() -> Array:
	var notes := []
	notes.append_array(SPRING_PHRASE)
	notes.append(["-", 0.5])
	for each in SPRING_PHRASE:
		notes.append([each[0], each[1], SPRING_ECHO])
	notes.append(["-", 1.0])
	notes.append_array(SPRING_SECOND)
	return notes


## Danse macabre: the harp striking midnight (a bell's clang under it), the fiddle's tuning on
## sustained strings, then the waltz on a dry fiddle over plucked strings' oom-pah-pah.
static func _danse_macabre(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var beat := 60.0 / DANSE_TEMPO
	var out := PackedFloat32Array()
	for strike in DANSE_STRIKES:
		var at := strike * 3.0 * beat
		out = Synth.add(out, Synth.pluck(Synth.note_hz("D4"), 2.2, rng, 0.5, 0.997), at, 0.5)
		out = Synth.add(out, Synth.bell(Synth.note_hz("D3"), 2.2, 2.76, 1.5, 2.5), at, 0.3)
	var tuning_at := DANSE_STRIKES * 3.0 * beat
	var tuning := Synth.low(Synth.sequence(DANSE_TUNING, DANSE_TEMPO, func(hz, secs): return _strings(hz, secs)), 2800.0)
	out = Synth.add(out, tuning, tuning_at, 0.4)
	var waltz_at := tuning_at + beats(DANSE_TUNING) * beat
	var waltz := danse_notes().slice(_danse_intro().size())
	var fiddle := Synth.low(Synth.sequence(waltz, DANSE_TEMPO, func(hz, secs): return _violin(hz, secs)), 3000.0)
	var under := []
	for bar in DANSE_BARS.size() * 2:
		var chords: Array = DANSE_BARS[bar % DANSE_BARS.size()]
		under.append([chords[0], 1.0])
		under.append([chords[1], 1.0, 0.6])
		under.append([chords[2], 1.0, 0.6])
	under.append([["G2", "D3", "G3"], 3.0])  # (the last chord, ringing)
	var pizz := Synth.sequence(under, DANSE_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.2, 0.6), rng, 0.45, 0.99))
	out = Synth.add(out, Synth.scale(fiddle, 0.5), waltz_at, 1.0)
	out = Synth.add(out, pizz, waltz_at, 0.45)
	return Synth.reverb(out, 0.6, 0.2)


## Danse macabre's notes, start to end (the harp's strikes and the tuning as their beats, then
## the waltz low, the waltz an octave up from its G, and the last chord).
static func danse_notes() -> Array:
	var notes := _danse_intro()
	notes.append_array(DANSE_WALTZ)
	notes[_danse_intro().size()] = [["G4", "Bb4", "D5", "G5"], 1.0]  # (bar 33's first beat: the chord)
	for each in DANSE_WALTZ:
		notes.append([_octave_up(str(each[0])) if str(each[0]) != "-" else "-", each[1]])
	notes[_danse_intro().size() + DANSE_WALTZ.size()] = ["G4", 1.0]  # (the low phrase's last G, then up)
	notes.append(DANSE_END)
	return notes


## Midnight's strikes (a D each bar) and the tuning, as notes.
static func _danse_intro() -> Array:
	var notes := []
	for _strike in DANSE_STRIKES:
		notes.append(["D4", 3.0])
	notes.append_array(DANSE_TUNING)
	return notes


## Doraji taryeong: the melody plucked on a gayageum, a soft flute doubling it, over a low
## drone (G and D, bowed quietly a bar at a time) and a soft drum on each bar's first beat.
static func _doraji(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var beat := 60.0 / DORAJI_TEMPO
	var bars := int(beats(DORAJI) / 3.0)
	var gayageum := Synth.sequence(DORAJI, DORAJI_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.6, 1.8), rng, 0.5, 0.996))
	var flute := Synth.sequence(DORAJI, DORAJI_TEMPO, func(hz, secs): return _flute(hz, secs, rng))
	var drone_notes := []
	for _bar in bars:
		drone_notes.append([["G2", "D3"], 3.0])
	var drone := Synth.low(Synth.sequence(drone_notes, DORAJI_TEMPO, func(hz, secs): return _strings(hz, secs)), 900.0)
	var drums := PackedFloat32Array()
	for bar in bars:
		drums = Synth.add(drums, _soft_drum(rng), bar * 3.0 * beat, 1.0 if bar % 2 == 0 else 0.7)
	var out := Synth.scale(gayageum, 0.6)
	out = Synth.add(out, flute, 0.0, 0.18)
	out = Synth.add(out, drone, 0.0, 0.12)
	out = Synth.add(out, drums, 0.0, 0.3)
	return Synth.reverb(out, 0.5, 0.16)


## Beethoven's Fifth: the motif on the strings in unison, doubled an octave down, a timpani on
## each held note and under the last chord.
static func _fate(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var high := Synth.sequence(FATE, FATE_TEMPO, func(hz, secs): return _strings(hz, secs))
	var low := Synth.sequence(FATE, FATE_TEMPO, func(hz, secs): return _strings(hz * 0.5, secs))
	var out := Synth.low(Synth.add(Synth.scale(high, 0.5), low, 0.0, 0.4), 2600.0)
	var beat := 60.0 / FATE_TEMPO
	var at := 0.0
	for each in FATE:
		if float(each[1]) >= 2.0:  # (the held notes: the timpani under them)
			out = Synth.add(out, _timpani(Synth.note_hz("C2" if each[0] is Array else "G2"), rng), at * beat, 0.5)
		at += float(each[1])
	return Synth.reverb(out, 0.6, 0.2)


## Für Elise: the melody on a soft piano, the left hand's broken chords under it.
static func _fur_elise() -> PackedFloat32Array:
	var right := Synth.sequence(ELISE, ELISE_TEMPO, func(hz, secs): return _piano(hz, secs, 1.6 if secs < 1.0 else 3.0))
	var left := Synth.low(Synth.sequence(ELISE_LEFT, ELISE_TEMPO, func(hz, secs): return _piano(hz, secs, 1.2 if secs < 1.0 else 3.0)), 2000.0)
	return Synth.reverb(Synth.add(Synth.scale(right, 0.6), left, 0.0, 0.35), 0.6, 0.2)


## Eine kleine Nachtmusik: bright violins over a held bass.
static func _nachtmusik() -> PackedFloat32Array:
	var violins := Synth.low(Synth.sequence(NACHT, NACHT_TEMPO, func(hz, secs): return _violin(hz, secs)), 3400.0)
	var bass := Synth.low(Synth.sequence(NACHT_BASS, NACHT_TEMPO, func(hz, secs): return _strings(hz, secs)), 900.0)
	return Synth.reverb(Synth.add(Synth.scale(violins, 0.6), bass, 0.0, 0.25), 0.45, 0.16)


## The Bridal Chorus: a soft organ (a horn's voice, held) over held strings.
static func _bridal_chorus() -> PackedFloat32Array:
	var organ := Synth.sequence(BRIDAL, BRIDAL_TEMPO, func(hz, secs): return _horn(hz, secs))
	var under := Synth.low(Synth.sequence(BRIDAL_CHORDS, BRIDAL_TEMPO, func(hz, secs): return _strings(hz, secs)), 1200.0)
	return Synth.reverb(Synth.add(Synth.scale(organ, 0.55), under, 0.0, 0.3), 0.75, 0.25)


## The Turkish March: a bright pluck, a little like a harpsichord, over an oom-pah bass.
static func _turkish_march(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var tune := Synth.sequence(TURKISH, TURKISH_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.25, 0.8), rng, 0.8, 0.993))
	var bass := [["-", 1.0]]  # (the pickup)
	for root in TURKISH_BASS:
		bass.append([root, 1.0])
		bass.append([[_octave_up(root), _octave_up(_octave_up(root))], 1.0, 0.6])
	var oompah := Synth.sequence(bass, TURKISH_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs, 0.5), rng, 0.4, 0.99))
	return Synth.reverb(Synth.add(Synth.scale(tune, 0.6), oompah, 0.0, 0.35), 0.35, 0.12)


## A folk song's backing in 9/8: the janggu on each dotted quarter (the first of a bar
## strongest), and a low drone on each bar's chord (ARIRANG_DRONES).
static func _folk_backing(bars: Array, tempo: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var beat := 60.0 / tempo
	var drums := PackedFloat32Array()
	var drone := []
	for k in bars.size():
		for d in 3:
			drums = Synth.add(drums, _soft_drum(rng), (k * 4.5 + d * 1.5) * beat, 1.0 if d == 0 else 0.55)
		drone.append([ARIRANG_DRONES[bars[k]], 4.5])
	var low := Synth.low(Synth.sequence(drone, tempo, func(hz, secs): return _strings(hz, secs)), 900.0)
	return Synth.add(Synth.scale(drums, 0.3), low, 0.0, 0.12)


## Miryang Arirang: a plucked gayageum, the janggu's lilt and a drone.
static func _miryang(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var gayageum := Synth.sequence(MIRYANG, MIRYANG_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.5, 1.4), rng, 0.55, 0.996))
	return Synth.reverb(Synth.add(Synth.scale(gayageum, 0.6), _folk_backing(MIRYANG_BARS, MIRYANG_TEMPO, rng), 0.0, 1.0), 0.45, 0.15)


## Jindo Arirang: twice through, a bamboo flute over a plucked gayageum and the janggu, the
## gayageum louder the second time (everyone joining in).
static func _jindo(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var once := beats(JINDO) * 60.0 / JINDO_TEMPO
	var flute := Synth.sequence(JINDO, JINDO_TEMPO, func(hz, secs): return _flute(hz, secs, rng))
	var gayageum := Synth.sequence(JINDO, JINDO_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.5, 1.4), rng, 0.5, 0.996))
	var backing := _folk_backing(["G", "G", "G", "G", "G", "G", "G", "G"], JINDO_TEMPO, rng)
	var out := PackedFloat32Array()
	for k in 2:
		var lap := Synth.add(Synth.scale(flute, 0.4), gayageum, 0.0, 0.35 if k == 0 else 0.6)
		out = Synth.add(out, Synth.add(lap, backing, 0.0, 1.0), k * once)
	return Synth.reverb(out, 0.5, 0.16)


## Ganggang-sullae's notes, once round: the answers and the calls in the score's order.
static func ganggang_notes() -> Array:
	var notes := []
	for bar in GANGGANG_BARS:
		notes.append_array(GANGGANG_ANSWER if str(bar) == "answer" else GANGGANG_CALLS[int(bar)])
	return notes


## Ganggang-sullae: the chorus (two voices an octave apart, singing gang-gang-sul-lae) answering
## the flute's calls over a drum and a drone on F, twice round, the second faster.
static func _ganggang(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var at := 0.0
	for tempo in GANGGANG_TEMPOS:
		var beat := 60.0 / float(tempo)
		var lap := PackedFloat32Array()
		var bar_at := 0.0
		for bar in GANGGANG_BARS:
			if str(bar) == "answer":
				var t := 0.0
				for k in GANGGANG_ANSWER.size():
					var secs := float(GANGGANG_ANSWER[k][1]) * beat
					var hz := Synth.note_hz(GANGGANG_ANSWER[k][0])
					var vowel: String = GANGGANG_VOWELS[k]
					var sung := Synth.voice(secs, hz, hz, vowel, vowel, rng, 0.1, 1.2, 0.02)
					sung = Synth.add(sung, Synth.voice(secs, hz * 0.5, hz * 0.5, vowel, vowel, rng, 0.1, 1.0, 0.02), 0.0, 0.6)
					lap = Synth.add(lap, Synth.shaped(sung, [[0.0, 0.0], [0.04, 1.0], [maxf(secs - 0.05, 0.05), 0.8], [secs, 0.0]]), bar_at + t, 0.5)
					t += secs
			else:
				lap = Synth.add(lap, Synth.sequence(GANGGANG_CALLS[int(bar)], float(tempo), func(hz, secs): return _flute(hz, secs, rng)), bar_at, 0.45)
			for d in 4:  # (the drum on each dotted quarter of 12/8)
				lap = Synth.add(lap, _soft_drum(rng), bar_at + d * 1.5 * beat, 0.35 if d == 0 else 0.2)
			lap = Synth.add(lap, Synth.low(_strings(Synth.note_hz("F2"), 6.0 * beat), 900.0), bar_at, 0.1)
			bar_at += 6.0 * beat
		out = Synth.add(out, lap, at)
		at += bar_at
	return Synth.reverb(out, 0.55, 0.18)


## The William Tell finale: the call on a horn, the gallop and the galop on brass (doubled an
## octave down the second time), over a galloping plucked bass with a hi-hat on the off-beats.
static func _william_tell(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var beat := 60.0 / TELL_TEMPO
	var notes := tell_notes()
	var call_beats := beats(TELL_CALL) * 2.0
	var end_beats := beats([TELL_END])
	var lead := Synth.sequence(notes, TELL_TEMPO, func(hz, secs): return _brass(hz, secs))
	var up_at := beats(notes) - beats(TELL_GALOP) - end_beats  # (beats: where the galop goes up)
	var doubled := notes.slice(notes.size() - TELL_GALOP.size(), notes.size() - 1).map(
		func(each): return [_octave_down(str(each[0])) if str(each[0]) != "-" else "-", each[1]])
	var low_double := Synth.sequence(doubled, TELL_TEMPO, func(hz, secs): return _brass(hz, secs))
	var under := []
	for _half in 4:  # (the gallop: B, in its rhythm)
		under.append_array([["B1", 0.5], ["B2", 0.25], ["B2", 0.25], ["B1", 0.5], ["B2", 0.5]])
	under.append([["B1", "B2"], 2.0])
	under.append(["-", 2.0])
	for half in TELL_HALVES + TELL_HALVES:
		var chord: Array = TELL_CHORDS[half]
		under.append_array([[chord[0], 0.5], [chord[1], 0.5], [chord[0], 0.5], [chord[1], 0.5]])
	under.append([["E2", "E3"], end_beats])
	var bass := Synth.sequence(under, TELL_TEMPO, func(hz, secs): return Synth.pluck(hz, minf(secs + 0.1, 0.4), rng, 0.4, 0.985))
	var hats := PackedFloat32Array()
	var hat_beats := beats(notes) - call_beats - end_beats
	for eighth in int(hat_beats * 2.0):
		if eighth % 2 == 1:  # (the off-beats)
			hats = Synth.add(hats, _hat(rng), (call_beats + eighth * 0.5) * beat, 1.0)
	var out := Synth.scale(lead, 0.5)
	out = Synth.add(out, low_double, up_at * beat, 0.25)
	out = Synth.add(out, bass, call_beats * beat, 0.45)
	out = Synth.add(out, hats, 0.0, 0.15)
	return Synth.reverb(out, 0.45, 0.15)


## The William Tell finale's notes, start to end: the call twice, two bars of galloping and the
## held B into the pickup, the galop low and then an octave up, and the last chord.
static func tell_notes() -> Array:
	var notes := []
	notes.append_array(TELL_CALL)
	notes.append_array(TELL_CALL)
	for _half in 4:
		notes.append_array(TELL_GALLOP)
	notes.append_array(TELL_HOLD)
	notes.append_array(TELL_GALOP)
	for each in TELL_GALOP:
		notes.append([_octave_up(str(each[0])), each[1]])
	notes[notes.size() - 2] = ["-", 0.5]  # (no pickup after the last bar: a breath, then the chord)
	notes.remove_at(notes.size() - 1)
	notes.append(TELL_END)
	return notes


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


## A timpani stroke as long as its note (Mars' drumming, every stroke of it): a boom dying
## away by the next stroke or so, the stick's thud on top.
static func _timp_stroke(hz: float, secs: float, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var length := clampf(secs * 1.5, 0.25, 0.9)
	var boom := Synth.shaped(Synth.mix(Synth.tone(hz, length), 1.0, Synth.tone(hz * 1.5, length), 0.25), [[0.0, 1.0], [0.06, 0.7], [length, 0.0]])
	var thud := Synth.shaped(Synth.noise_band(0.05, rng, 80.0, 600.0), [[0.0, 1.0], [0.05, 0.0]])
	return Synth.add(boom, thud, 0.0, 0.5)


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


## A soft piano: a sine with a little of its second and third harmonics, struck and dying
## away, ringing up to `ring` seconds past its beat's start. Made in one pass (the Nocturne's
## hundreds of notes: five passes a note took twice as long as the Canon to make).
static func _piano(hz: float, secs: float, ring: float) -> PackedFloat32Array:
	var length := minf(secs + 0.6, ring)
	var n := Synth.seconds(length)
	var out := PackedFloat32Array()
	out.resize(n)
	var step := TAU * hz / Synth.RATE
	for i in n:
		var t := float(i) / Synth.RATE
		var level := t / 0.006 if t < 0.006 else (1.0 - 0.4 * (t - 0.006) / 0.244 if t < 0.25 else 0.6 * (length - t) / (length - 0.25))
		var phase := step * i
		out[i] = (sin(phase) + 0.3 * sin(2.0 * phase) + 0.1 * sin(3.0 * phase)) * level
	return out


## A music box: a little bell an octave up (FM, as Synth.bell) over its plain tine, plinking
## and ringing on; made in one pass, as the piano is.
static func _music_box(hz: float, secs: float) -> PackedFloat32Array:
	var ring := minf(secs + 1.0, 2.2)
	var n := Synth.seconds(ring)
	var out := PackedFloat32Array()
	out.resize(n)
	var step := TAU * hz * 2.0 / Synth.RATE
	for i in n:
		var t := float(i) / Synth.RATE
		var phase := step * i
		var bell := sin(phase + 0.9 * exp(-t * 4.5) * sin(3.5 * phase)) * exp(-t * 3.0)
		out[i] = 0.5 * bell + 0.4 * sin(phase) * (1.0 - t / ring)
	return Synth.faded(out, 0.002, 0.05)


## Violins: two saws a hair apart with a light vibrato, bowed crisply (Baroque, short and
## detached); made in one pass a note, as the piano is, and softened after, a whole line at once.
static func _violin(hz: float, secs: float) -> PackedFloat32Array:
	var length := maxf(secs * 0.85, 0.06)
	var n := Synth.seconds(length)
	var out := PackedFloat32Array()
	out.resize(n)
	var a := 0.0
	var b := 0.0
	for i in n:
		var t := float(i) / Synth.RATE
		var wobble := 1.0 + 0.004 * sin(TAU * 5.5 * t)
		a = fmod(a + hz * 1.003 * wobble / Synth.RATE, 1.0)
		b = fmod(b + hz * 0.997 * wobble / Synth.RATE, 1.0)
		var level := minf(t / 0.015, 1.0) * (1.0 - 0.35 * t / length) * minf((length - t) / 0.02, 1.0)
		out[i] = (a + b - 1.0) * level
	return out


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
