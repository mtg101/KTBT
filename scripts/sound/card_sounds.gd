extends RefCounted
## The PD's cards in sound (sound step 1b): each card its own sound in the scene as it's played,
## besides its caption's sting (its "sound" in rules/plants.gd CARDS), and the card slapped down
## on the desk. A phone ringing until it's answered, a text's buzz and chime, a regular rung,
## the rain's gust, the storm, the breaker, a song from the noraebang across the street, the
## news bulletin, the ex's piano chord, the chaebol's car, Joseon's gayageum, gossip's gasp, the
## quiz's ding-dong, the hidden camera's pizzicato, the penalty's gong, the blind date's
## heartbeat, the mission's spy riff, the round's bottles, small world's double ding, the cue
## card, the interview, the first snow, and a made-up jingle for each of the five sponsors.
## Every tune here is our own: nobody's real ringtone, message sound, news theme or jingle.
## Each a recipe of the kit (synth.gd); Ambience.make makes them, found by name alone.

const Synth = preload("res://scripts/sound/synth.gd")
const KitSounds = preload("res://scripts/sound/kit_sounds.gd")
const Tunes = preload("res://scripts/sound/tunes.gd")

## The scene's sounds (the Sound slider, as Ambience.SOUNDS), each one's loudness (dB).
const SOUNDS := {
	"card_phone": -14.0, "card_text": -15.0, "card_text_from": -15.0, "card_regular_in": -14.0,
	"card_rain": -13.0, "card_first_snow": -15.0, "card_wild_weather": -11.0, "card_power_goes": -12.0,
	"card_phone_answer": -12.0, "card_noraebang_2": -13.0, "card_noraebang_3": -10.0,
	"card_noraebang": -16.0, "card_breaking_news": -13.0, "card_ex_walks_past": -12.0, "card_chaebol": -13.0,
	"card_joseon": -13.0, "card_gossip": -14.0, "card_quiz": -13.0, "card_hidden_camera": -14.0,
	"card_penalty": -12.0, "card_blind_date": -14.0, "card_mission": -14.0, "card_round_on": -15.0,
	"card_small_world": -13.0, "card_cue_card": -15.0, "card_interview": -14.0, "card_power_back": -15.0,
	"sponsor_haejang_hero": -13.0, "sponsor_glow_up": -13.0, "sponsor_kkul_ginseng": -13.0,
	"sponsor_banjjak": -13.0, "sponsor_dalbit_taxi": -13.0,
}
## The desk's: the card slapped down (the Effects slider, with the clicks: Ambience.STINGS).
const DESK := "card_slap"

## Each sponsor's jingle: [notes, tempo, sound] (made up: a bright run for the hangover drink,
## a shimmer for the face mist, a sturdy one for the ginseng, a phone's sparkle, a taxi's horn-like).
const JINGLES := {
	"haejang_hero": [[["C5", 0.5], ["E5", 0.5], ["G5", 0.5], ["C6", 1.5]], 150.0, "brass"],
	"glow_up": [[["E6", 0.25], ["G6", 0.25], ["B6", 0.25], ["E7", 1.25]], 140.0, "bell"],
	"kkul_ginseng": [[["G4", 0.5], ["G4", 0.5], ["D5", 0.5], ["B4", 0.5], ["G5", 1.0]], 140.0, "pluck"],
	"banjjak": [[["A5", 0.25], ["E6", 0.25], ["A6", 0.25], ["C#7", 0.25], ["E7", 1.0]], 150.0, "bell"],
	"dalbit_taxi": [[["F4", 0.5], ["A4", 0.5], ["C5", 0.5], [["F4", "A4", "C5", "F5"], 1.5]], 140.0, "brass"],
}

## The made-up ringtone (a trill and a rise), the messages' chimes, and the ringback's tones.
const RINGTONE := [["B5", 0.25], ["E6", 0.25], ["B5", 0.25], ["E6", 0.25], ["G#6", 0.5], ["-", 0.5]]
const CHIME := [["G6", 0.5], ["D7", 1.0]]
const CHIME_FROM := [["E6", 0.25], ["A6", 0.25], ["E7", 1.0]]
const SPY := [["E3", 0.5], ["G3", 0.25], ["A3", 0.25], ["Bb3", 0.5], ["A3", 0.5], ["G3", 0.5], ["E3", 0.5], ["-", 0.5], ["B3", 1.0]]
const SNEAK := [["E4", 0.5], ["-", 0.5], ["F#4", 0.5], ["-", 0.5], ["G4", 0.5], ["-", 0.25], ["B4", 0.25], ["A#4", 0.5], ["-", 0.5], ["E4", 0.5], ["D#5", 0.5]]
## The phone card rings until their line picks it up: a ring (card_phone) every RING_EVERY
## real seconds, MOST_RINGS at most (then it rings out), and the clack when it's answered.
const RING_EVERY := 2.4
const MOST_RINGS := 8
const ANSWER := "card_phone_answer"
## The noraebang's song: Doraji taryeong (Tunes.DORAJI, traditional), sung tipsy and off-key in
## the booth across the street over a cheap backing, heard each time its door opens: the first
## two lines, the next two, then the eheyo refrain with the machine's score fanfare and a cheer,
## each louder than the last (their levels in SOUNDS), seconds apart through the moment.
const NORAEBANG_DOORS := [["card_noraebang", 0.0], ["card_noraebang_2", 14.0], ["card_noraebang_3", 28.0]]
const SONG_TEMPO := 110.0
const SONG_VOWELS := ["o", "a", "i", "o", "a", "i", "a", "o", "a", "i", "e", "a", "o"]
## The backing's chord under each bar (three beats, in G): G, G, Em, D, ...
const SONG_ROOTS := {"G": ["G2", "B2", "D3"], "Em": ["E2", "G2", "B2"], "D": ["D2", "F#2", "A2"], "C": ["C3", "E3", "G3"]}
const SONG_BARS := ["G", "G", "Em", "D"]

## What each should measure (tools/check_sounds.py, as KitSounds.EXPECT).
const EXPECT := {
	"card_slap": {"seconds": [0.1, 0.4]},
	"card_phone": {"seconds": [1.4, 2.6]},
	"card_phone_answer": {"seconds": [0.05, 0.8]},
	"card_text": {"seconds": [1.2, 2.2], "notes": [0.0, 0.22]},
	"card_text_from": {"seconds": [1.2, 2.2], "notes": [0.0, 0.22]},
	"card_regular_in": {"seconds": [4.2, 5.5], "band": [300.0, 3400.0]},
	"card_rain": {"seconds": [2.2, 3.2], "noisy": true},
	"card_first_snow": {"seconds": [3.2, 4.4]},
	"card_wild_weather": {"seconds": [3.0, 4.5]},
	"card_power_goes": {"seconds": [1.2, 2.2]},
	"card_noraebang": {"seconds": [7.5, 9.5], "band": [0.0, 1200.0]},
	"card_noraebang_2": {"seconds": [7.5, 9.5], "band": [0.0, 1200.0]},
	"card_noraebang_3": {"seconds": [8.0, 10.5], "band": [0.0, 1200.0]},
	"card_breaking_news": {"seconds": [2.5, 4.0], "band": [140.0, 7000.0]},
	"card_ex_walks_past": {"seconds": [3.5, 4.6]},
	"card_chaebol": {"seconds": [2.5, 4.0]},
	"card_joseon": {"seconds": [4.8, 6.2]},
	"card_gossip": {"seconds": [2.0, 3.6]},
	"card_quiz": {"seconds": [2.5, 4.0], "pitch": [[0.05, 659.3]]},
	"card_hidden_camera": {"seconds": [2.2, 3.4]},
	"card_penalty": {"seconds": [2.5, 4.5]},
	"card_blind_date": {"seconds": [3.0, 4.2]},
	"card_mission": {"seconds": [2.2, 3.5]},
	"card_round_on": {"seconds": [1.8, 3.0]},
	"card_small_world": {"seconds": [1.2, 2.4], "notes": [0.0, 0.25]},
	"card_cue_card": {"seconds": [0.8, 1.6]},
	"card_interview": {"seconds": [1.5, 2.6]},
	"card_power_back": {"seconds": [1.8, 2.8], "pitch": [[1.0, 120.0]]},
	"sponsor_haejang_hero": {"seconds": [1.0, 2.4]},
	"sponsor_glow_up": {"seconds": [0.9, 2.4]},
	"sponsor_kkul_ginseng": {"seconds": [1.0, 2.4]},
	"sponsor_banjjak": {"seconds": [0.9, 2.4]},
	"sponsor_dalbit_taxi": {"seconds": [1.2, 2.6]},
}


## The power card's lights coming back (Ambience.power_cut): the fridge shuddering on.
const POWER_BACK := "card_power_back"


## A card's scene sound ("" for none): its own, or (the sponsor's cards) the sponsor's jingle.
static func for_card(card: String, sponsor: String = "") -> String:
	if sponsor != "" and SOUNDS.has("sponsor_" + sponsor):
		return "sponsor_" + sponsor
	return "card_" + card if SOUNDS.has("card_" + card) else ""


static func make(sound: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	if sound.begins_with("sponsor_"):
		return _jingle(JINGLES.get(sound.trim_prefix("sponsor_"), JINGLES["haejang_hero"]), rng)
	match sound:
		"card_slap":  # the card slapped down on the desk: a flat smack and the desk's knock
			var smack := Synth.shaped(Synth.noise_band(0.06, rng, 400.0, 6000.0), [[0.0, 1.0], [0.06, 0.0]])
			return Synth.add(smack, Synth.shaped(Synth.sweep(180.0, 90.0, 0.12), [[0.0, 1.0], [0.12, 0.0]]), 0.0, 0.8)
		"card_phone":  # one ring: the phone buzzing on the counter, its ringtone once through its speaker (rung again until answered: Ambience)
			var ring := Synth.through_phone(Synth.sequence(RINGTONE, 150.0, func(hz, secs): return Synth.bell(hz, secs + 0.1, 1.0, 0.6, 5.0)))
			return Synth.in_tent(Synth.add(Synth.scale(ring, 0.8), Synth.motor(180.0, rng, 2, 0.5, 0.3, true), 0.0, 0.5))
		"card_phone_answer":  # the phone picked up: its clack, and the ring cut off
			return Synth.in_tent(_clack(rng))
		"card_text", "card_text_from":  # a double buzz on the table, then the message's chime
			var buzz := Synth.motor(200.0, rng, 2, 0.12, 0.1, true)
			var chime := Synth.through_phone(Synth.sequence(CHIME if sound == "card_text" else CHIME_FROM, 140.0, func(hz, secs): return Synth.bell(hz, secs + 0.3, 2.0, 1.0, 4.0)))
			return Synth.in_tent(Synth.add(buzz, chime, 0.5, 0.8))
		"card_regular_in":  # dialling (the keys' beeps), the ringback's long tones, answered
			var dial := PackedFloat32Array()
			for k in 6:
				var key := Synth.mix(Synth.tone(697.0 + 80.0 * (k % 3), 0.1), 0.5, Synth.tone(1209.0 + 130.0 * ((k * 2) % 3), 0.1), 0.5)
				dial = Synth.add(dial, Synth.faded(key), k * 0.16)
			for k in 2:
				var tone := Synth.faded(Synth.mix(Synth.tone(440.0, 1.0), 0.5, Synth.tone(480.0, 1.0), 0.5), 0.02, 0.05)
				dial = Synth.add(dial, tone, 1.3 + k * 1.6, 0.6)
			dial = Synth.add(dial, Synth.shaped(Synth.noise_band(0.04, rng, 500.0, 3000.0), [[0.0, 1.0], [0.04, 0.0]]), 4.5)
			return Synth.through_phone(dial)
		"card_rain":  # a gust, then the first heavy drops on the tarp, coming thicker
			var gust := Synth.shaped(Synth.band(Synth.brown(Synth.seconds(2.4), rng), 200.0, 1200.0), [[0.0, 0.0], [0.5, 1.0], [1.4, 0.5], [2.4, 0.0]])
			var n := Synth.seconds(2.4)
			var drops := Synth.shaped(Synth.low(Synth.drops(n, rng, 60.0, 300, 0.3), 1500.0), [[0.0, 0.0], [0.6, 0.4], [2.0, 1.0], [2.4, 0.0]])
			return Synth.in_tent(Synth.mix(Synth.normalized(gust), 0.6, Synth.normalized(drops), 0.8))
		"card_first_snow":  # a soft chime, high and slow, and the street hushing
			var chime := Synth.sequence([["E6", 0.5], ["B6", 0.5], ["G#6", 1.5]], 100.0, func(hz, secs): return Synth.bell(hz, secs + 0.8, 3.0, 0.8, 2.0))
			var hush := Synth.shaped(Synth.noise_band(2.2, rng, 300.0, 3000.0), [[0.0, 0.4], [2.2, 0.0]])
			return Synth.reverb(Synth.add(chime, hush, 0.0, 0.2), 0.7, 0.3)
		"card_wild_weather":  # a crack of thunder and its roll, the tarp snapping, the sign rattling
			var crack := Synth.shaped(Synth.white(Synth.seconds(0.25), rng), [[0.0, 1.0], [0.02, 0.8], [0.25, 0.0]])
			var roll := Synth.shaped(Synth.low(Synth.brown(Synth.seconds(3.2), rng), 220.0), [[0.0, 0.0], [0.1, 1.0], [1.2, 0.6], [3.2, 0.0]])
			var storm := Synth.add(crack, Synth.normalized(roll), 0.05, 0.9)
			storm = Synth.add(storm, KitSounds.make("kit_tarp"), 1.4, 0.6)
			for k in 10:  # (the sign rattling on its hooks)
				storm = Synth.add(storm, Synth.shaped(Synth.noise_band(0.02, rng, 1500.0, 5000.0), [[0.0, 1.0], [0.02, 0.0]]), 1.9 + k * 0.07 + rng.randf() * 0.03, 0.35)
			return Synth.in_tent(storm)
		"card_power_goes":  # the breaker's clunk, and the hum dying away under it: then nothing
			var clunk := Synth.add(Synth.shaped(Synth.sweep(90.0, 50.0, 0.15), [[0.0, 1.0], [0.15, 0.0]]), Synth.shaped(Synth.noise_band(0.03, rng, 800.0, 4000.0), [[0.0, 1.0], [0.03, 0.0]]), 0.0, 0.7)
			var dying := Synth.shaped(Synth.mix(Synth.sweep(120.0, 40.0, 1.2), 0.7, Synth.sweep(240.0, 80.0, 1.2), 0.3), [[0.0, 0.6], [1.2, 0.0]])
			return Synth.in_tent(Synth.add(clunk, dying, 0.02, 0.8))
		"card_noraebang", "card_noraebang_2", "card_noraebang_3":  # the booth's door opening across the street: a verse of Doraji, tipsy and off-key
			return _noraebang(NORAEBANG_DOORS.map(func(d): return d[0]).find(sound), rng)
		"card_breaking_news":  # the bulletin's dum-de-dum: timpani, a brass stab, a teletype ticking (on a TV)
			var news := PackedFloat32Array()
			for hit in [[0.0, 196.0], [0.3, 196.0], [0.45, 261.6], [0.9, 196.0]]:  # (a TV speaker has no real bass)
				news = Synth.add(news, Synth.shaped(Synth.sweep(float(hit[1]) * 1.05, float(hit[1]), 0.6), [[0.0, 1.0], [0.6, 0.0]]), float(hit[0]))
			var stab := PackedFloat32Array()
			for hz in [392.0, 493.9, 587.3]:
				stab = Synth.add(stab, Synth.biquad(Synth.tone(hz, 0.5, "saw"), "low", 2500.0), 0.0, 0.3)
			news = Synth.add(news, Synth.shaped(stab, [[0.0, 0.0], [0.02, 1.0], [0.5, 0.0]]), 0.9, 0.7)
			for k in 20:
				news = Synth.add(news, Synth.shaped(Synth.noise_band(0.012, rng, 2000.0, 6000.0), [[0.0, 1.0], [0.012, 0.0]]), 1.4 + k * 0.07, 0.3)
			return Synth.on_tv(news)
		"card_ex_walks_past":  # time slowing: one heavy piano chord, ringing, and a heartbeat under it
			var chord := PackedFloat32Array()
			for hz in [110.0, 164.8, 220.0, 261.6, 329.6]:
				chord = Synth.add(chord, Synth.pluck(hz, 2.8, rng, 0.35, 0.999), 0.0, 0.3)
			for at in [0.6, 0.85, 1.6, 1.85]:
				chord = Synth.add(chord, Synth.shaped(Synth.sweep(70.0, 45.0, 0.15), [[0.0, 1.0], [0.15, 0.0]]), at, 0.5)
			return Synth.reverb(chord, 0.6, 0.25)
		"card_chaebol":  # a big car's deep horn down the street, its engine pulling up, the door's thunk
			var horn := Synth.shaped(Synth.biquad(Synth.mix(Synth.tone(185.0, 0.7, "saw"), 0.5, Synth.tone(233.0, 0.7, "saw"), 0.5), "low", 1200.0), [[0.0, 0.0], [0.03, 1.0], [0.6, 0.9], [0.7, 0.0]])
			var car := Synth.across_street(horn)
			var engine := Synth.shaped(Synth.low(Synth.add(Synth.sweep(55.0, 40.0, 1.6, "saw"), Synth.scale(Synth.brown(Synth.seconds(1.6), rng), 0.5)), 300.0), [[0.0, 0.0], [0.4, 1.0], [1.4, 0.6], [1.6, 0.0]])
			car = Synth.add(car, engine, 0.8, 0.6)
			var thunk := Synth.shaped(Synth.add(Synth.sweep(100.0, 50.0, 0.2), Synth.scale(Synth.noise_band(0.05, rng, 200.0, 1500.0), 0.5)), [[0.0, 1.0], [0.2, 0.0]])
			return Synth.add(car, thunk, 2.6, 0.8)
		"card_joseon":  # a gayageum's sweep down the strings, and a gong: time slipping back
			var sweep := Synth.sequence([["D6", 0.25], ["B5", 0.25], ["A5", 0.25], ["G5", 0.25], ["E5", 0.25], ["D5", 0.25], ["B4", 0.25], ["G4", 1.0]], 220.0, func(hz, _secs): return Synth.pluck(hz, 1.2, rng, 0.6, 0.997))
			return Synth.reverb(Synth.add(sweep, KitSounds.make("kit_gong"), 0.9, 0.5), 0.5, 0.2)
		"card_gossip":  # a gasp, then whispers
			return Synth.add(KitSounds.make("kit_gasp"), KitSounds.make("kit_whisper"), 0.5, 0.9)
		"card_quiz":  # the quiz's ding-dong and a clock ticking
			var quiz := KitSounds.make("kit_chime")
			for k in 6:
				quiz = Synth.add(quiz, Synth.shaped(Synth.tone(1800.0 if k % 2 == 0 else 1500.0, 0.02), [[0.0, 1.0], [0.02, 0.0]]), 1.3 + k * 0.33, 0.35)
			return quiz
		"card_hidden_camera":  # sneaky pizzicato: short plucks creeping up, tiptoeing
			return Synth.in_tent(Synth.sequence(SNEAK, 150.0, func(hz, _secs): return Synth.pluck(hz, 0.25, rng, 0.4, 0.98)))
		"card_penalty":  # a gong, and a forehead flick's ttak!
			var flick := Synth.add(Synth.shaped(Synth.noise_band(0.02, rng, 2000.0, 8000.0), [[0.0, 1.0], [0.02, 0.0]]), Synth.shaped(Synth.tone(1100.0, 0.05, "triangle"), [[0.0, 1.0], [0.05, 0.0]]), 0.0, 0.6)
			return Synth.add(KitSounds.make("kit_gong"), flick, 1.2)
		"card_blind_date":  # a heartbeat's flutter, and a harp running up
			var date := PackedFloat32Array()
			for at in [0.0, 0.18, 0.5, 0.68, 1.0, 1.18]:
				date = Synth.add(date, Synth.shaped(Synth.sweep(75.0, 50.0, 0.12), [[0.0, 1.0], [0.12, 0.0]]), at, 0.6)
			var harp := Synth.sequence([["C5", 0.25], ["E5", 0.25], ["G5", 0.25], ["B5", 0.25], ["D6", 0.25], ["E6", 1.0]], 200.0, func(hz, _secs): return Synth.pluck(hz, 1.2, rng, 0.5, 0.998))
			return Synth.reverb(Synth.add(date, harp, 0.9, 0.7), 0.5, 0.2)
		"card_mission":  # a spy film's riff: a twangy bass line, a cymbal's shimmer
			var riff := Synth.sequence(SPY, 150.0, func(hz, secs): return Synth.clip(Synth.pluck(hz, secs + 0.2, rng, 0.8, 0.995), 2.5))
			var shimmer := Synth.shaped(Synth.noise_band(1.2, rng, 5000.0, 9500.0), [[0.0, 0.0], [0.6, 0.3], [1.2, 0.0]])
			return Synth.in_tent(Synth.add(riff, shimmer, Synth.length_of(riff) - 1.2, 0.5))
		"card_round_on":  # bottles set down along the counter, their caps popping
			var bottles := PackedFloat32Array()
			for k in 4:
				var bottle := Synth.add(Synth.shaped(Synth.tone(900.0 + 70.0 * k, 0.15, "triangle"), [[0.0, 1.0], [0.15, 0.0]]), Synth.scale(Synth.bell(2400.0 + 150.0 * k, 0.3, 2.3, 0.8, 9.0), 0.5))
				bottles = Synth.add(bottles, bottle, k * 0.28, 0.7)
				var cap := Synth.shaped(Synth.add(Synth.sweep(500.0, 1500.0, 0.04), Synth.noise_band(0.04, rng, 2000.0, 7000.0)), [[0.0, 1.0], [0.04, 0.0]])
				bottles = Synth.add(bottles, cap, 1.3 + k * 0.2, 0.6)
			return Synth.in_tent(bottles)
		"card_small_world":  # a double ding, bright: what are the chances?
			var ding := Synth.bell(1318.5, 1.0, 2.0, 1.2, 3.5)
			return Synth.in_tent(Synth.add(ding.duplicate(), ding, 0.25, 0.9))
		"card_cue_card":  # the card flicked, then a marker's squeak across it
			var flick := Synth.shaped(Synth.noise_band(0.05, rng, 800.0, 6000.0), [[0.0, 1.0], [0.05, 0.0]])
			for k in 3:
				var squeak := Synth.shaped(Synth.add(Synth.sweep(1800.0 + 200.0 * k, 2600.0, 0.12, "triangle"), Synth.scale(Synth.noise_band(0.12, rng, 2000.0, 5000.0), 0.4)), [[0.0, 0.0], [0.02, 0.7], [0.12, 0.0]])
				flick = Synth.add(flick, squeak, 0.3 + k * 0.17, 0.5)
			return Synth.in_tent(flick)
		"card_power_back":  # the power back: the drinks fridge's compressor shuddering on, rattling, then humming
			var motor := Synth.mix(Synth.tone(120.0, 2.0), 0.7, Synth.biquad(Synth.tone(120.0, 2.0, "saw"), "low", 500.0), 0.5)  # (Korea's 60Hz mains: a 120Hz hum)
			var rattle := Synth.envelope(motor.size(), [[0.0, 0.0], [0.05, 1.0], [0.4, 0.4], [2.0, 0.4]])
			for i in motor.size():
				var t := float(i) / Synth.RATE
				var shudder := 1.0 + (0.8 * sin(TAU * 13.0 * t) if t < 0.5 else 0.0)  # (it judders as it starts)
				motor[i] *= rattle[i] * shudder
			motor = Synth.add(motor, Synth.shaped(Synth.noise_band(0.4, rng, 300.0, 2500.0), [[0.0, 0.0], [0.05, 0.6], [0.4, 0.0]]), 0.0, 0.4)
			return Synth.in_tent(Synth.shaped(motor, [[0.0, 1.0], [1.4, 1.0], [2.0, 0.0]]))
		"card_interview":  # the tent falling away (the room going quiet), then the camera's beep
			var room := Synth.shaped(Synth.biquad(Synth.brown(Synth.seconds(1.2), rng), "low", 600.0), [[0.0, 0.8], [1.2, 0.0]])
			var beep := Synth.faded(Synth.tone(2000.0, 0.12), 0.003, 0.02)
			return Synth.add(Synth.add(room, beep, 1.3, 0.5), beep, 1.5, 0.5)
	return PackedFloat32Array([0.0, 0.0])


## The phone's still ringing after this many rings: ring again (or it rings out).
static func rings_again(rings: int) -> bool:
	return rings < MOST_RINGS


## Which part of Doraji each door opening sings (0, 1, 2): the notes.
static func song_part(part: int) -> Array:
	var song: Array = Tunes.DORAJI
	match part:
		0:
			return song.slice(0, 12)
		1:
			return song.slice(12, 25)
	return song.slice(song.size() - 16)


## The noraebang's door opening on part (0, 1, 2) of the song: the latch and the booth's
## noise swelling out, a tipsy voice off-key over a cheap backing, the door swinging shut (the
## last part: the score's fanfare and a cheer first), all across the street.
static func _noraebang(part: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var notes := song_part(part)
	var beat := 60.0 / SONG_TEMPO
	var bars: Array = []
	for k in ceili(Tunes.beats(notes) / 3.0):
		bars.append([SONG_ROOTS[SONG_BARS[k % SONG_BARS.size()]], 3.0])
	var backing := Synth.sequence(bars, SONG_TEMPO, func(hz, secs): return Synth.faded(Synth.scale(Synth.tone(hz, secs, "square"), 0.3), 0.01, 0.1))
	var voice := PackedFloat32Array()
	var at := 0.0
	for k in notes.size():
		var secs := float(notes[k][1]) * beat
		var hz := Synth.note_hz(notes[k][0]) * rng.randf_range(0.95, 1.05)  # (off-key)
		var vowel: String = SONG_VOWELS[k % SONG_VOWELS.size()]
		var sung := Synth.shaped(Synth.voice(secs, hz * 0.98, hz * 1.02, vowel, vowel, rng, 0.15, 1.0, 0.03), [[0.0, 0.0], [0.04, 1.0], [maxf(secs - 0.04, 0.05), 0.8], [secs, 0.0]])
		voice = Synth.add(voice, sung, at)
		at += secs
	var song := Synth.mix(backing, 0.6, voice, 0.9)
	var length := Synth.length_of(song)
	if part == 2:
		var fanfare := Synth.sequence([["C5", 0.25], ["E5", 0.25], ["G5", 0.25], [["C5", "E5", "G5", "C6"], 1.0]], 160.0, func(hz, secs): return Synth.faded(Synth.tone(hz, secs, "square"), 0.005, 0.1))
		song = Synth.add(song, Synth.scale(fanfare, 0.5), length)
		song = Synth.add(song, Synth.shaped(Synth.band(Synth.white(Synth.seconds(1.0), rng), 400.0, 3000.0), [[0.0, 0.0], [0.1, 1.0], [1.0, 0.0]]), length + 0.5, 0.4)
		length = Synth.length_of(song)
	var latch := Synth.shaped(Synth.noise_band(0.05, rng, 800.0, 5000.0), [[0.0, 1.0], [0.05, 0.0]])
	var opened := Synth.add(Synth.scale(latch, 0.6), Synth.shaped(song, [[0.0, 0.2], [0.3, 1.0], [length - 0.3, 1.0], [length, 0.3]]), 0.15)
	var thud := Synth.shaped(Synth.sweep(110.0, 60.0, 0.2), [[0.0, 1.0], [0.2, 0.0]])
	return Synth.across_street(Synth.add(opened, thud, length + 0.15, 0.7))


## A phone answered: the clack of it picked up.
static func _clack(rng: RandomNumberGenerator) -> PackedFloat32Array:
	return Synth.add(Synth.shaped(Synth.noise_band(0.04, rng, 600.0, 5000.0), [[0.0, 1.0], [0.04, 0.0]]), Synth.shaped(Synth.tone(320.0, 0.06, "triangle"), [[0.0, 0.8], [0.06, 0.0]]), 0.0, 0.6)


## A sponsor's made-up jingle: [notes, tempo, "brass" | "bell" | "pluck"], on a TV.
static func _jingle(how: Array, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var voice := str(how[2])
	var jingle := Synth.sequence(how[0], float(how[1]), func(hz, secs):
		match voice:
			"bell":
				return Synth.bell(hz, secs + 0.4, 3.0, 1.5, 4.0)
			"pluck":
				return Synth.pluck(hz, secs + 0.3, rng, 0.7, 0.996)
		return Synth.shaped(Synth.biquad(Synth.tone(hz, secs + 0.1, "saw"), "low", minf(hz * 4.0, 5000.0)), [[0.0, 0.0], [0.03, 1.0], [secs, 0.8], [secs + 0.1, 0.0]]))
	return Synth.on_tv(jingle)
