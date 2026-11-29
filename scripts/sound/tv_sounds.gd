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
	"tv_dugeun": {"seconds": [1.0, 2.0], "notes": [0.0, 0.2, 0.7, 0.9]},
	"tv_harp": {"seconds": [1.2, 2.6]},
	"tv_caw": {"seconds": [2.4, 3.4], "notes": [0.0, 0.75]},
	"tv_thwack": {"seconds": [0.2, 0.9]},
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
		"tv_harp":  # warm: a harp's sweep, up and gently down
			return Synth.reverb(Synth.sequence([["C5", 0.25], ["E5", 0.25], ["G5", 0.25], ["C6", 0.25], ["E6", 0.25], ["G6", 1.0]], 240.0, func(hz, _secs): return Synth.pluck(hz, 1.0, rng, 0.45, 0.998)), 0.5, 0.2)
		"tv_caw":  # an awkward silence: the crow's caw (까악 까악)
			return KitSounds.make("kit_caw")
		"tv_thwack":  # a roast: a punch's thwack
			var smack := Synth.shaped(Synth.biquad(Synth.white(Synth.seconds(0.1), rng), "band", 1200.0, 0.8), [[0.0, 1.0], [0.1, 0.0]])
			var body := Synth.shaped(Synth.sweep(160.0, 50.0, 0.3), [[0.0, 1.0], [0.3, 0.0]])
			return Synth.clip(Synth.add(smack, body, 0.0, 1.0), 2.0)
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
