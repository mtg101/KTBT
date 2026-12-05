extends RefCounted
## The TV pops (sound step 1c): the captions' and reactions' stings made in K-TV's way, each
## its own instead of one of six shared ones. A crowd's bustle for the rush, one cricket for the
## quiet, a boxing bell for a bill fight (and the owner's way in), a curious pluck for a chat
## starting, a shutter rattling down at closing, one slow piano note at dawn, a heartbeat for a
## couple (and 두근두근, sweet), tiptoeing for a hoesik escape, a till's ka-ching, a level-up
## chime, a mic's squeal and a tambourine, a brass fanfare for hwaiting, a handbell for last
## orders, a bigger fanfare for the founding regulars, a munch, coins pouring, claps for 369, an
## owl for a late guest, one lonely pluck, glasses clinking, a cap popping off, hands slapping,
## a glug and a ship's horn sinking, tense ticking; and the reactions' harp (warm), crow's caw
## (awkward) and punch (roast). On the Effects slider (Ambience.STINGS), mixed in SoundCues.MIX.
## Each a recipe of the kit (synth.gd); Ambience.make makes them, found by name alone.

const Synth = preload("res://scripts/sound/synth.gd")
const KitSounds = preload("res://scripts/sound/kit_sounds.gd")
const OpeningSounds = preload("res://scripts/sound/opening_sounds.gd")

## (Their levels are in Ambience.STINGS and their mix in SoundCues.MIX: the captions' rank 1, the
## reactions' rank 2.)
const REACTIONS := ["tv_dugeun", "tv_harp", "tv_caw", "tv_thwack"]
## The sad trombone's four notes (Hz): G3, F#3, F3, and the long E3.
const TROMBONE := [196.0, 185.0, 174.6, 164.8]

## What each should measure (tools/check_sounds.py, as KitSounds.EXPECT): all short, a sting.
const EXPECT := {
	"tv_bustle": {"seconds": [1.0, 2.2], "noisy": true},
	"tv_cricket": {"seconds": [0.8, 1.6]},
	"tv_bell": {"seconds": [1.0, 2.2], "notes": [0.0, 0.3]},
	"tv_curious": {"seconds": [0.6, 1.4], "notes": [0.0, 0.15]},
	"tv_shutter_down": {"seconds": [1.0, 2.0]},
	"tv_piano": {"seconds": [2.8, 4.0], "pitch": [[0.3, 523.3]]},
	"tv_heartbeat": {"seconds": [1.0, 2.0], "notes": [0.0, 0.2, 0.7, 0.9]},
	"tv_tiptoe": {"seconds": [0.9, 1.8]},
	"tv_kaching": {"seconds": [0.8, 1.8]},
	"tv_levelup": {"seconds": [0.5, 1.4], "notes": [0.0, 0.08, 0.16, 0.24]},
	"tv_mic": {"seconds": [1.2, 2.2]},
	"tv_fanfare": {"seconds": [1.2, 2.4]},
	"tv_handbell": {"seconds": [1.0, 2.2], "notes": [0.0, 0.25, 0.5]},
	"tv_fanfare_big": {"seconds": [2.6, 4.2]},
	"tv_munch": {"seconds": [0.6, 1.4], "noisy": true},
	"tv_coins": {"seconds": [0.8, 1.8]},
	"tv_claps": {"seconds": [0.6, 1.4], "notes": [0.0, 0.25, 0.5]},
	"tv_owl": {"seconds": [1.4, 2.4]},
	"tv_lonely": {"seconds": [2.8, 4.0], "pitch": [[0.2, 220.0]]},
	"tv_cheers": {"seconds": [1.0, 2.2], "notes": [0.0, 0.12]},
	"tv_cap": {"seconds": [0.5, 1.2]},
	"tv_slaps": {"seconds": [0.8, 1.6]},
	"tv_titanic": {"seconds": [1.6, 3.0]},
	"tv_tick": {"seconds": [1.0, 2.0]},
	"tv_bleep": {"seconds": [0.3, 0.45], "pitch": [[0.15, 1000.0]]},
	"tv_dugeun": {"seconds": [1.0, 2.0], "notes": [0.0, 0.2, 0.7, 0.9]},
	"tv_harp": {"seconds": [1.2, 2.6]},
	"tv_caw": {"seconds": [2.4, 3.4], "notes": [0.0, 0.75]},
	"tv_thwack": {"seconds": [0.2, 0.9]},
	# The six old shared stings remade in K-TV's way (sound step 1): the shock's dun-dun-DUN as
	# an orchestra hit, 삐뽀삐뽀's siren, a swish, 반짝's celesta, 딩동댕's xylophone, 뿅's pop, 냥.
	"dun": {"seconds": [2.0, 3.2], "notes": [0.0, 0.28, 0.56]},
	"siren": {"seconds": [1.6, 2.5]},
	"whoosh": {"seconds": [0.5, 1.0], "noisy": true},
	"sparkle": {"seconds": [1.5, 2.6], "notes": [0.0, 0.12, 0.24, 0.36]},
	"ding": {"seconds": [1.0, 2.0], "notes": [0.0, 0.15, 0.3]},
	"pop": {"seconds": [0.2, 0.6]},
	"nyang": {"seconds": [0.6, 1.3]},
	# The screens' sounds (SoundCues.SCREENS: the 3am screens, the desk's ratings line, the edit).
	"screen_rung_up": {"seconds": [2.6, 4.4]},
	"screen_drumroll": {"seconds": [1.6, 2.4], "noisy": true},
	"screen_reveal": {"seconds": [1.4, 2.6]},
	"screen_bump": {"seconds": [0.15, 0.5], "rising": true},
	"screen_peak": {"seconds": [1.0, 2.2], "notes": [0.0, 0.12, 0.24]},
	"screen_page": {"seconds": [0.3, 0.7], "noisy": true},
	"screen_stamp": {"seconds": [0.15, 0.5]},
	"screen_shutter": {"seconds": [0.15, 0.45]},
	"screen_post": {"seconds": [0.2, 0.6], "notes": [0.0, 0.09]},
	"screen_comment": {"seconds": [0.03, 0.2]},
	"screen_tape": {"seconds": [0.15, 0.5]},
	"screen_clock": {"seconds": [1.8, 2.6], "notes": [0.0, 0.5, 1.0, 1.5]},
	"screen_pin": {"seconds": [0.08, 0.35]},
	"screen_refused": {"seconds": [0.3, 0.7]},
	# The PD's soundboard (SoundCues.SOUNDBOARD): boing remade as 띠용, and the sad trombone.
	"boing": {"seconds": [0.6, 1.2], "rising": true},
	"tv_trombone": {"seconds": [2.4, 3.4], "pitch": [[0.2, 196.0]], "notes": [0.0, 0.45, 0.9, 1.35]},
}


static func make(sound: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	match sound:
		"tv_bustle":  # the after-work rush: a crowd's bustle swelling, voices and footsteps
			var n := Synth.seconds(1.5)
			var voices := Synth.band(Synth.syllables(n, rng), 200.0, 3000.0)
			for k in 8:
				voices = Synth.add(voices, Synth.shaped(Synth.noise_band(0.04, rng, 200.0, 2000.0), [[0.0, 1.0], [0.04, 0.0]]), 0.1 + k * 0.16, 0.4)
			return Synth.shaped(Synth.normalized(voices), [[0.0, 0.0], [0.9, 1.0], [1.5, 0.0]])
		"tv_cricket":  # the variety show's silence: one cricket, chirping twice
			var cricket := PackedFloat32Array()
			for chirp in [0.0, 0.6]:
				for k in 3:
					cricket = Synth.add(cricket, Synth.shaped(Synth.tone(4400.0, 0.03), [[0.0, 0.0], [0.005, 1.0], [0.03, 0.0]]), chirp + k * 0.05, 0.6)
			cricket.resize(Synth.seconds(1.1))
			return cricket
		"tv_bell":  # a boxing bell: ding-ding!
			var ding := Synth.bell(1250.0, 1.2, 2.76, 3.0, 3.0)
			return Synth.add(ding.duplicate(), ding, 0.3, 0.9)
		"tv_curious":  # a curious "oh?": two plucks, the second up a fifth
			return Synth.add(Synth.pluck(392.0, 0.6, rng, 0.5, 0.99), Synth.pluck(587.3, 0.8, rng, 0.5, 0.993), 0.15)
		"tv_shutter_down":  # a metal shutter rattling down, and its clang at the bottom
			var rattle := PackedFloat32Array()
			var at := 0.0
			while at < 0.9:
				rattle = Synth.add(rattle, Synth.shaped(Synth.noise_band(0.015, rng, 800.0, 5000.0), [[0.0, 1.0], [0.015, 0.0]]), at, rng.randf_range(0.4, 0.8))
				at += 0.03
			var clang := Synth.add(Synth.bell(300.0, 0.6, 2.3, 3.0, 6.0), Synth.shaped(Synth.sweep(120.0, 60.0, 0.15), [[0.0, 1.0], [0.15, 0.0]]))
			return Synth.add(rattle, clang, 0.92)
		"tv_piano":  # dawn: one slow piano note, ringing on
			return Synth.reverb(Synth.pluck(523.3, 2.2, rng, 0.35, 0.9995), 0.6, 0.25)
		"tv_heartbeat", "tv_dugeun":  # a heartbeat: thump-thump, twice (두근두근)
			var beat := PackedFloat32Array()
			for at in [0.0, 0.2, 0.7, 0.9]:
				beat = Synth.add(beat, Synth.shaped(Synth.sweep(80.0, 45.0, 0.16), [[0.0, 1.0], [0.16, 0.0]]), at, 1.0 if int(at * 10) % 7 == 0 else 0.7)
			beat.resize(Synth.seconds(1.3))
			return Synth.clip(beat, 1.5)
		"tv_tiptoe":  # sneaking off: tiptoeing pizzicato, up and up
			return Synth.sequence([["E4", 0.5], ["-", 0.25], ["G4", 0.5], ["-", 0.25], ["A4", 0.5], ["B4", 0.5]], 180.0, func(hz, _secs): return Synth.pluck(hz, 0.3, rng, 0.4, 0.98))
		"tv_kaching":  # a till: the drawer's slide and clunk, and its bell
			var drawer := Synth.shaped(Synth.noise_band(0.18, rng, 300.0, 2500.0), [[0.0, 0.3], [0.15, 1.0], [0.18, 0.0]])
			drawer = Synth.add(drawer, Synth.shaped(Synth.sweep(150.0, 80.0, 0.08), [[0.0, 1.0], [0.08, 0.0]]), 0.17)
			return Synth.add(drawer, Synth.bell(2093.0, 1.0, 2.0, 1.4, 3.5), 0.22, 0.9)
		"tv_levelup":  # friendlier: a level-up chime, square blips running up
			return Synth.sequence([["C6", 0.25], ["E6", 0.25], ["G6", 0.25], ["C7", 1.0]], 190.0, func(hz, secs): return Synth.shaped(Synth.tone(hz, secs + 0.05, "square"), [[0.0, 0.5], [secs + 0.05, 0.0]]))
		"tv_mic":  # the spoon as a mic: feedback's squeal, then a tambourine
			var squeal := Synth.shaped(Synth.sweep(2600.0, 3100.0, 0.6), [[0.0, 0.0], [0.4, 0.6], [0.6, 0.0]])
			for k in 4:
				var jingle := Synth.shaped(Synth.noise_band(0.12, rng, 5000.0, 10000.0), [[0.0, 1.0], [0.12, 0.0]])
				squeal = Synth.add(squeal, Synth.add(jingle, Synth.scale(Synth.bell(5200.0, 0.1, 1.4, 2.0, 30.0), 0.3)), 0.7 + k * 0.2, 0.6)
			return squeal
		"tv_fanfare":  # hwaiting!: a short brass fanfare
			return Synth.reverb(Synth.sequence([["G4", 0.33], ["G4", 0.33], ["G4", 0.33], ["C5", 1.5]], 140.0, func(hz, secs): return Synth.add(OpeningSounds._brass(hz, secs), OpeningSounds._brass(hz * 1.5, secs), 0.0, 0.4)), 0.3, 0.12)
		"tv_handbell":  # last orders: a handbell rung, three times
			var ring := PackedFloat32Array()
			for k in 3:
				ring = Synth.add(ring, Synth.bell(1568.0, 0.9, 2.4, 2.0, 4.0), k * 0.25, 0.8)
			return ring
		"tv_fanfare_big":  # the founding regulars: a bigger fanfare, with drums
			return OpeningSounds._fanfare([["C5", 0.5], ["E5", 0.5], ["G5", 1.0], ["E5", 0.5], ["G5", 0.5], [["C5", "E5", "G5", "C6"], 2.0]],
				[["C3", 3.0], ["C3", 2.0]], true, rng)
		"tv_munch":  # eating: munch, munch, munch
			var munch := PackedFloat32Array()
			for k in 3:
				munch = Synth.add(munch, Synth.shaped(Synth.band(Synth.white(Synth.seconds(0.15), rng), 300.0, 3500.0), [[0.0, 0.0], [0.02, 1.0], [0.15, 0.0]]), k * 0.28, 0.8)
			return munch
		"tv_coins":  # a big spender: coins pouring out
			var coins := PackedFloat32Array()
			for k in 18:
				coins = Synth.add(coins, Synth.bell(rng.randf_range(3000.0, 5500.0), 0.25, 1.41, 1.0, 14.0), k * 0.045 + rng.randf() * 0.02, rng.randf_range(0.3, 0.7))
			return coins
		"tv_claps":  # 369: claps, on the beat
			var claps := PackedFloat32Array()
			for k in 3:
				var clap := Synth.shaped(Synth.biquad(Synth.white(Synth.seconds(0.08), rng), "band", 1500.0, 1.2), [[0.0, 1.0], [0.08, 0.0]])
				claps = Synth.add(claps, clap, k * 0.25)
			claps.resize(Synth.seconds(0.9))
			return claps
		"tv_owl":  # a late guest: an owl's hoo-hoo
			var hoo := Synth.shaped(Synth.voice(0.35, 420.0, 380.0, "u", "u", rng, 0.1, 1.0, 0.0), [[0.0, 0.0], [0.05, 1.0], [0.3, 0.7], [0.35, 0.0]])
			return Synth.reverb(Synth.add(hoo.duplicate(), hoo, 0.5, 0.8), 0.5, 0.2)
		"tv_lonely":  # drinking alone: one lonely pluck, low
			return Synth.reverb(Synth.pluck(220.0, 2.2, rng, 0.3, 0.999), 0.6, 0.25)
		"tv_cheers":  # cheers!: glasses clinking, and a bright ding
			var clink := Synth.add(Synth.bell(2600.0, 0.5, 2.3, 1.0, 9.0), Synth.bell(2900.0, 0.5, 2.3, 1.0, 9.0), 0.12, 0.8)
			return Synth.add(clink, Synth.bell(1760.0, 1.0, 2.0, 1.2, 3.5), 0.4, 0.6)
		"tv_cap":  # another round: a bottle cap popping off, and the fizz
			var pop := Synth.shaped(Synth.add(Synth.sweep(400.0, 1600.0, 0.04), Synth.noise_band(0.04, rng, 1500.0, 7000.0)), [[0.0, 1.0], [0.04, 0.0]])
			var fizz := Synth.shaped(Synth.noise_band(0.6, rng, 4000.0, 9000.0), [[0.0, 0.0], [0.05, 0.4], [0.6, 0.0]])
			return Synth.add(pop, fizz, 0.05)
		"tv_slaps":  # the apartment game: hands slapping as they stack, higher and higher
			var slaps := PackedFloat32Array()
			for k in 5:
				var slap := Synth.shaped(Synth.biquad(Synth.white(Synth.seconds(0.06), rng), "band", 900.0 + k * 200.0, 1.5), [[0.0, 1.0], [0.06, 0.0]])
				slaps = Synth.add(slaps, slap, k * 0.16)
			slaps.resize(Synth.seconds(1.0))
			return slaps
		"tv_titanic":  # the Titanic game: a glug, and a ship's horn sinking
			var glug := PackedFloat32Array()
			for k in 4:
				glug = Synth.add(glug, Synth.shaped(Synth.sweep(180.0, 320.0, 0.08), [[0.0, 0.0], [0.02, 1.0], [0.08, 0.0]]), k * 0.12, 0.6)
			var horn := Synth.shaped(Synth.biquad(Synth.sweep(110.0, 78.0, 1.6, "saw"), "low", 700.0), [[0.0, 0.0], [0.1, 1.0], [1.3, 0.7], [1.6, 0.0]])
			return Synth.add(glug, horn, 0.55, 0.9)
		"tv_tick":  # nunchi: tense ticking, getting quicker
			var ticks := PackedFloat32Array()
			var at := 0.0
			var gap := 0.3
			while at < 1.3:
				ticks = Synth.add(ticks, Synth.shaped(Synth.tone(1700.0, 0.02), [[0.0, 1.0], [0.02, 0.0]]), at, 0.7)
				at += gap
				gap = maxf(0.08, gap * 0.8)
			ticks.resize(Synth.seconds(1.4))
			return ticks
		"tv_bleep":  # the show's bleep over a sworn word (삐—): the 1 kHz tone
			return Synth.shaped(Synth.tone(1000.0, 0.36), [[0.0, 0.0], [0.01, 0.8], [0.35, 0.8], [0.36, 0.0]])
		"tv_harp":  # warm: a harp's sweep, up and gently down
			return Synth.reverb(Synth.sequence([["C5", 0.25], ["E5", 0.25], ["G5", 0.25], ["C6", 0.25], ["E6", 0.25], ["G6", 1.0]], 240.0, func(hz, _secs): return Synth.pluck(hz, 1.0, rng, 0.45, 0.998)), 0.5, 0.2)
		"tv_caw":  # an awkward silence: the crow's caw (까악 까악)
			return KitSounds.make("kit_caw")
		"tv_thwack":  # a roast: a punch's thwack
			var smack := Synth.shaped(Synth.biquad(Synth.white(Synth.seconds(0.1), rng), "band", 1200.0, 0.8), [[0.0, 1.0], [0.1, 0.0]])
			var body := Synth.shaped(Synth.sweep(160.0, 50.0, 0.3), [[0.0, 1.0], [0.3, 0.0]])
			return Synth.clip(Synth.add(smack, body, 0.0, 1.0), 2.0)
		"dun":  # 충격!: the dun-dun-DUN as an orchestra hit: brass and strings stabbing down, timpani, the last with a crash
			var hits := PackedFloat32Array()
			for k in 3:
				var root := float([110.0, 103.8, 92.5][k])
				var last := k == 2
				var secs := 1.0 if last else 0.22
				var stab := PackedFloat32Array()
				for ratio in [1.0, 1.5, 2.0, 2.4]:  # (a root, its fifth, the octave and a minor third over it)
					stab = Synth.add(stab, OpeningSounds._brass(root * ratio * 2.0, secs), 0.0, 0.35)
					stab = Synth.add(stab, Synth.shaped(Synth.biquad(Synth.tone(root * ratio, secs, "saw"), "low", 1800.0), [[0.0, 1.0], [secs, 0.0]]), 0.0, 0.3)
				var timp := Synth.add(Synth.shaped(Synth.sweep(root * 0.9, root * 0.5, 0.5), [[0.0, 1.0], [0.5, 0.0]]), Synth.shaped(Synth.noise_band(0.05, rng, 100.0, 1500.0), [[0.0, 1.0], [0.05, 0.0]]), 0.0, 0.5)
				stab = Synth.add(stab, timp, 0.0, 1.2)
				if last:
					stab = Synth.add(stab, OpeningSounds._crash(rng), 0.0, 0.5)
				hits = Synth.add(hits, Synth.faded(stab, 0.004, 0.05), k * 0.28, 1.0 if last else 0.7)
			return Synth.reverb(Synth.clip(hits, 1.3), 0.4, 0.22)
		"siren":  # 삐뽀삐뽀: a cartoon emergency, two tones high-low with the warble of a light spinning
			var m := Synth.seconds(1.6)
			var wail := PackedFloat32Array()
			wail.resize(m)
			var phase := 0.0
			for i in m:
				var t := float(i) / Synth.RATE
				var f := (988.0 if int(t / 0.2) % 2 == 0 else 740.0) * (1.0 + 0.012 * sin(TAU * 11.0 * t))
				phase += TAU * f / Synth.RATE
				wail[i] = (Synth.wave_at(phase / TAU, "square") * 0.35 + sin(phase)) * minf(1.0, t / 0.02) * minf(1.0, (1.6 - t) / 0.15)
			return Synth.reverb(Synth.biquad(wail, "low", 3500.0), 0.3, 0.15)
		"whoosh":  # a swish across the screen: air rising and falling, a swoop under it
			var m := Synth.seconds(0.7)
			var air := Synth.white(m, rng)
			var low := Synth.band(air, 300.0, 900.0)
			var high := Synth.band(air, 1500.0, 6000.0)
			for i in m:
				var u := float(i) / m
				air[i] = (low[i] * (1.0 - sin(PI * u)) + high[i] * sin(PI * u)) * pow(sin(PI * u), 1.5)
			return Synth.add(air, Synth.shaped(Synth.sweep(300.0, 900.0, 0.6), [[0.0, 0.0], [0.35, 0.15], [0.6, 0.0]]), 0.05)
		"sparkle":  # 반짝: a celesta running up, a shimmer of chimes ringing on
			var run := Synth.sequence([["G6", 0.25], ["C7", 0.25], ["E7", 0.25], ["G7", 0.25], ["C8", 1.0]], 125.0, func(hz, _secs): return Synth.bell(minf(hz, 4186.0), 0.8, 4.0, 1.2, 5.0))
			for k in 6:
				run = Synth.add(run, Synth.bell(rng.randf_range(3000.0, 4400.0), 0.4, 2.0, 0.6, 9.0), 0.55 + k * 0.07, 0.25)
			return Synth.reverb(run, 0.4, 0.2)
		"ding":  # 딩동댕: the right answer on a xylophone, three bright notes rising
			return Synth.reverb(Synth.sequence([["C6", 0.375], ["E6", 0.375], ["G6", 1.0]], 150.0, func(hz, _secs): return Synth.bell(hz, 0.9, 3.98, 0.8, 6.0)), 0.3, 0.15)
		"pop":  # 뿅: a bubbly blip shooting up, with a mouth-pop on the front
			var m := Synth.seconds(0.28)
			var blip := PackedFloat32Array()
			blip.resize(m)
			var phase := 0.0
			for i in m:
				var t := float(i) / Synth.RATE
				phase += TAU * (420.0 + 2400.0 * minf(1.0, t / 0.08)) / Synth.RATE
				blip[i] = (sin(phase) + 0.2 * sin(phase * 2.0)) * minf(1.0, t / 0.004) * exp(-t * 14.0)
			return Synth.add(blip, Synth.shaped(Synth.noise_band(0.012, rng, 500.0, 3000.0), [[0.0, 1.0], [0.012, 0.0]]), 0.0, 0.4)
		"nyang":  # 냥!: a cartoon cat's "nya-ang", up and down, bright
			var cry := Synth.voice(0.45, 620.0, 760.0, "i", "a", rng, 0.08, 1.45, 0.02)
			var tail := Synth.voice(0.2, 760.0, 560.0, "a", "eu", rng, 0.08, 1.45, 0.0)
			var meow := Synth.add(Synth.shaped(cry, [[0.0, 0.0], [0.04, 0.8], [0.45, 1.0]]), Synth.shaped(tail, [[0.0, 1.0], [0.2, 0.0]]), 0.42)
			return Synth.reverb(meow, 0.2, 0.12)
		"screen_rung_up":  # the show moving up a rung: the brass climbing, drums, a crash on the top
			return OpeningSounds._fanfare([["G4", 0.5], ["C5", 0.5], ["E5", 0.5], ["G5", 0.5], ["C6", 0.5], ["E6", 0.5], [["C5", "E5", "G5", "C6"], 2.0]],
				[["C3", 1.0], ["G2", 1.0], ["C3", 1.0], ["C3", 2.0]], true, rng)
		"screen_drumroll":  # the ratings coming: a snare roll swelling
			var roll := PackedFloat32Array()
			var at := 0.0
			while at < 1.7:
				roll = Synth.add(roll, OpeningSounds._snare(rng), at, 0.25 + 0.6 * at / 1.7)
				at += 0.045
			return roll
		"screen_reveal":  # ...and the reveal: a cymbal crash and a bright brass chord
			var chord := PackedFloat32Array()
			for hz in [261.6, 329.6, 392.0, 523.3]:
				chord = Synth.add(chord, OpeningSounds._brass(hz, 1.0), 0.0, 0.3)
			chord = Synth.add(chord, OpeningSounds._kick(), 0.0, 0.9)
			return Synth.reverb(Synth.add(chord, OpeningSounds._crash(rng), 0.0, 0.6), 0.35, 0.15)
		"screen_bump":  # the minute ratings ticking up: a rising blip
			return Synth.shaped(Synth.sweep(700.0, 1400.0, 0.18, "triangle"), [[0.0, 0.0], [0.01, 1.0], [0.18, 0.0]])
		"screen_peak":  # the night's peak so far: a bright chime, three notes up
			return Synth.reverb(Synth.sequence([["E6", 0.25], ["G#6", 0.25], ["B6", 1.0]], 125.0, func(hz, _secs): return Synth.bell(hz, 0.8, 2.0, 1.2, 4.0)), 0.3, 0.15)
		"screen_page":  # a diary page turning: paper sliding and settling
			var swish := Synth.shaped(Synth.noise_band(0.35, rng, 900.0, 6000.0), [[0.0, 0.0], [0.12, 1.0], [0.3, 0.3], [0.35, 0.0]])
			return Synth.add(swish, Synth.shaped(Synth.noise_band(0.05, rng, 200.0, 1200.0), [[0.0, 1.0], [0.05, 0.0]]), 0.32, 0.5)
		"screen_stamp":  # the diary's stamp thunked down: a dull knock with the rubber's slap
			var knock := Synth.shaped(Synth.sweep(140.0, 70.0, 0.18), [[0.0, 1.0], [0.18, 0.0]])
			return Synth.add(knock, Synth.shaped(Synth.noise_band(0.03, rng, 300.0, 2500.0), [[0.0, 1.0], [0.03, 0.0]]), 0.0, 0.6)
		"screen_shutter":  # a camera's click: a polaroid, a casting photo
			return KitSounds.make("kit_shutter")
		"screen_post":  # a post going up: a made-up app's two-note blip
			return Synth.sequence([["A6", 0.25], ["E7", 0.5]], 170.0, func(hz, secs): return Synth.shaped(Synth.tone(hz, secs + 0.05), [[0.0, 0.0], [0.005, 1.0], [secs + 0.05, 0.0]]))
		"screen_comment":  # a viewer's comment scrolling in: a soft tick
			return Synth.shaped(Synth.add(Synth.tone(2400.0, 0.04), Synth.noise_band(0.02, rng, 2000.0, 6000.0), 0.0, 0.3), [[0.0, 1.0], [0.04, 0.0]])
		"screen_tape":  # the edit suite's tape deck: a key pressed down and the transport's clunk
			var key := Synth.shaped(Synth.noise_band(0.02, rng, 1500.0, 6000.0), [[0.0, 1.0], [0.02, 0.0]])
			return Synth.add(key, Synth.shaped(Synth.sweep(220.0, 110.0, 0.12, "triangle"), [[0.0, 1.0], [0.12, 0.0]]), 0.05, 0.8)
		"screen_clock":  # the edit waiting on the PD: a clock ticking, tick-tock
			var ticks := PackedFloat32Array()
			for k in 4:
				ticks = Synth.add(ticks, Synth.shaped(Synth.add(Synth.tone(2200.0 if k % 2 == 0 else 1700.0, 0.03), Synth.noise_band(0.02, rng, 2000.0, 7000.0), 0.0, 0.4), [[0.0, 1.0], [0.03, 0.0]]), k * 0.5, 0.8)
			ticks.resize(Synth.seconds(2.0))
			return ticks
		"screen_pin":  # a line pinned for the episode (or a write-in kept): a pin's click
			return Synth.add(Synth.shaped(Synth.noise_band(0.015, rng, 2500.0, 8000.0), [[0.0, 1.0], [0.015, 0.0]]), Synth.bell(3200.0, 0.12, 1.5, 0.5, 30.0), 0.0, 0.5)
		"screen_refused":  # a write-in the show won't air: a dull bup-bup, down
			var bup := PackedFloat32Array()
			for k in 2:
				bup = Synth.add(bup, Synth.shaped(Synth.tone(220.0 - k * 40.0, 0.14, "square"), [[0.0, 0.0], [0.01, 0.6], [0.14, 0.0]]), k * 0.18)
			return Synth.biquad(bup, "low", 1500.0)
		"boing":  # 띠용 (ttiyong): a doorstop spring twanged, rising and wobbling as it rings
			var m := Synth.seconds(0.9)
			var spring := PackedFloat32Array()
			spring.resize(m)
			var phase := 0.0
			for i in m:
				var t := float(i) / Synth.RATE
				var wobble := 1.0 + 0.22 * exp(-t * 3.0) * sin(TAU * 17.0 * t)
				var f := (260.0 + 420.0 * (1.0 - exp(-t * 3.5))) * wobble  # (up, and still wobbling)
				phase += TAU * f / Synth.RATE
				var twang := sin(phase) + 0.45 * sin(phase * 2.0) + 0.2 * sin(phase * 2.76)  # (a spring's ring: a touch metallic)
				spring[i] = twang * minf(1.0, t / 0.004) * exp(-t * 3.2)
			return spring
		"tv_trombone":  # the sad trombone: wah, wah, wah, waaah, a semitone down each, the last wobbling
			var m := Synth.seconds(2.9)
			var horn := PackedFloat32Array()
			horn.resize(m)
			for k in TROMBONE.size():
				var start := Synth.seconds(k * 0.45)
				var hold := 0.4 if k < 3 else 1.45
				var phase := 0.0
				for i in range(start, mini(m, start + Synth.seconds(hold + 0.05))):
					var t := float(i - start) / Synth.RATE
					var vibrato := 1.0 + (0.025 * sin(TAU * 6.0 * t) * minf(1.0, t / 0.3) if k == 3 else 0.0)
					var f := float(TROMBONE[k]) * vibrato * (1.0 - (0.03 * maxf(0.0, t - 0.9) if k == 3 else 0.0))
					phase += TAU * f / Synth.RATE
					var mute := clampf(t / 0.08, 0.0, 1.0) * (0.55 + 0.45 * sin(PI * minf(1.0, t / hold)))  # (the plunger mute opening: "wah")
					var tone := 0.0
					for h in range(1, 9):
						tone += sin(phase * h) / h * exp(-(h - 1) * (1.4 - mute))
					var level := minf(1.0, t / 0.02) * clampf((hold + 0.05 - t) / 0.08, 0.0, 1.0)
					horn[i] += tone * level * mute
			return horn
	return PackedFloat32Array([0.0, 0.0])
