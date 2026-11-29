extends RefCounted
## The busier night (sound step 2): the tent's one-offs beyond the counter's clink, pour and
## scrape. Footsteps arriving and leaving, an umbrella shaken off in the wet, the tarp's flap in
## the wind, people going by talking; chopsticks, a ladle in the odeng pot, a pan on the ring;
## the cat's purr and chirp; and closing up at 3am, the stools stacked and the tarp coming down.
## On the Sound slider (Ambience.SOUNDS' bus, under the weather's muffling), each a recipe of the
## kit (synth.gd), found by name alone (Ambience.make). What plays each: SoundCues.EVENTS (the
## night's events), Ambience (the umbrella, the tarp's flap, the passers-by, closing up).

const Synth = preload("res://scripts/sound/synth.gd")
const KitSounds = preload("res://scripts/sound/kit_sounds.gd")

## Each one's loudness (dB), as Ambience.SOUNDS.
const SOUNDS := {
	"steps": -21.0, "umbrella": -20.0, "tarp_flap": -21.0, "passersby": -25.0,
	"chopsticks": -21.0, "ladle": -22.0, "pan": -21.0, "purr": -20.0, "chirp": -19.0,
	"stools_stacked": -17.0, "tarp_down": -17.0,
}

## What each should measure (tools/check_sounds.py, as KitSounds.EXPECT).
const EXPECT := {
	"steps": {"seconds": [1.2, 2.2], "notes": [0.0, 0.35, 0.7, 1.05]},
	"umbrella": {"seconds": [0.8, 1.6], "noisy": true},
	"tarp_flap": {"seconds": [0.4, 1.0]},
	"passersby": {"seconds": [4.5, 6.0]},
	"chopsticks": {"seconds": [0.4, 1.0], "notes": [0.0, 0.12, 0.22]},
	"ladle": {"seconds": [0.8, 1.6]},
	"pan": {"seconds": [0.6, 1.4]},
	"purr": {"seconds": [2.0, 3.0]},
	"chirp": {"seconds": [0.3, 0.8]},
	"stools_stacked": {"seconds": [1.2, 2.2], "notes": [0.0, 0.45, 0.9]},
	"tarp_down": {"seconds": [1.4, 2.6], "noisy": true},
}

## The weathers someone shakes an umbrella off in, and the windy ones the tarp flaps in.
const WET := ["drizzle", "rain"]
const WINDY := ["breeze", "cold", "rain"]


static func make(sound: String) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sound)
	match sound:
		"steps":  # someone walking up (or off): four footsteps on the pavement, heel and toe
			var steps := PackedFloat32Array()
			for k in 4:
				var heel := Synth.shaped(Synth.add(Synth.noise_band(0.05, rng, 150.0, 1500.0), Synth.sweep(110.0, 70.0, 0.05), 0.0, 0.6), [[0.0, 1.0], [0.05, 0.0]])
				var toe := Synth.shaped(Synth.noise_band(0.03, rng, 600.0, 3500.0), [[0.0, 1.0], [0.03, 0.0]])
				steps = Synth.add(steps, Synth.add(heel, toe, 0.06, 0.4), k * 0.35, rng.randf_range(0.75, 1.0))
			steps.resize(Synth.seconds(1.5))
			return Synth.in_tent(steps)
		"umbrella":  # an umbrella shaken off at the tarp's edge: the canopy's whoosh and flaps, the drops flung off
			var shake := PackedFloat32Array()
			for k in 3:
				shake = Synth.add(shake, Synth.shaped(Synth.noise_band(0.18, rng, 300.0, 4000.0), [[0.0, 0.0], [0.05, 1.0], [0.18, 0.0]]), k * 0.22, 0.8)
			shake = Synth.add(shake, Synth.high(Synth.drops(Synth.seconds(0.9), rng, 40.0, 60, 0.3), 2500.0), 0.1, 0.5)
			return Synth.in_tent(Synth.add(shake, Synth.shaped(Synth.noise_band(0.06, rng, 1000.0, 5000.0), [[0.0, 1.0], [0.06, 0.0]]), 0.85, 0.6))
		"tarp_flap":  # the tarp catching the wind: a snap and its flutter
			return Synth.in_tent(Synth.add(KitSounds.make("kit_tarp"), Synth.shaped(Synth.noise_band(0.35, rng, 200.0, 1200.0), [[0.0, 0.6], [0.35, 0.0]]), 0.15, 0.5))
		"passersby":  # two people going by on the pavement, talking: up, then away
			var n := Synth.seconds(3.6)
			var talk := PackedFloat32Array()
			talk.resize(n)
			for who in 2:
				var low_hz := rng.randf_range(180.0, 320.0) * (1.0 + 0.5 * who)
				var carrier := Synth.band(Synth.white(n, rng), low_hz, low_hz * 4.0)
				var said := Synth.syllables(n, rng)
				for i in n:
					talk[i] += carrier[i] * said[i]
			return Synth.across_street(Synth.shaped(talk, [[0.0, 0.0], [1.4, 1.0], [2.2, 1.0], [3.6, 0.0]]))
		"chopsticks":  # metal chopsticks picked up and tapped together: three light clicks
			var taps := PackedFloat32Array()
			for at in [0.0, 0.12, 0.22]:
				taps = Synth.add(taps, Synth.bell(rng.randf_range(3800.0, 4400.0), 0.15, 1.7, 0.8, 30.0), at, 0.8)
			return Synth.in_tent(taps)
		"ladle":  # the ladle in the odeng pot: a dip and a stir, the broth's slosh and a clank on the rim
			var slosh := Synth.shaped(Synth.biquad(Synth.brown(Synth.seconds(0.6), rng), "band", 500.0, 0.9), [[0.0, 0.0], [0.15, 1.0], [0.6, 0.0]])
			return Synth.in_tent(Synth.add(slosh, Synth.bell(1250.0, 0.6, 2.4, 1.2, 7.0), 0.55, 0.5))
		"pan":  # a pan set on the ring: its clank, a little ring on
			var clank := Synth.add(Synth.bell(620.0, 0.9, 2.6, 2.0, 5.0), Synth.shaped(Synth.noise_band(0.03, rng, 600.0, 4000.0), [[0.0, 1.0], [0.03, 0.0]]), 0.0, 0.7)
			return Synth.in_tent(clank)
		"purr":  # the cat purring: a low rumble breathing in and out
			var m := Synth.seconds(2.2)
			var purr := Synth.biquad(Synth.brown(m, rng), "low", 400.0)
			for i in m:
				var t := float(i) / Synth.RATE
				var flutter := 0.5 + 0.5 * sin(TAU * 26.0 * t)  # (the purr's own buzz)
				var breath := 0.4 + 0.6 * pow(sin(PI * fmod(t, 1.1) / 1.1), 2.0)
				purr[i] *= flutter * breath
			return Synth.in_tent(Synth.shaped(purr, [[0.0, 0.0], [0.15, 1.0], [2.0, 1.0], [2.2, 0.0]]))
		"chirp":  # the cat's chirp: a quick trill up
			return Synth.in_tent(Synth.shaped(Synth.voice(0.22, 600.0, 1000.0, "i", "a", rng, 0.08, 1.45, 0.06), [[0.0, 0.0], [0.03, 1.0], [0.22, 0.0]]))
		"stools_stacked":  # closing up: plastic stools stacked, one on another, three times
			var stack := PackedFloat32Array()
			for k in 3:
				var knock := Synth.add(Synth.shaped(Synth.biquad(Synth.white(Synth.seconds(0.1), rng), "band", 700.0 + k * 90.0, 1.4), [[0.0, 1.0], [0.1, 0.0]]),
					Synth.shaped(Synth.sweep(260.0, 180.0, 0.12, "triangle"), [[0.0, 0.6], [0.12, 0.0]]))
				stack = Synth.add(stack, knock, k * 0.45, 0.9)
			stack.resize(Synth.seconds(1.5))
			return Synth.in_tent(stack)
		"tarp_down":  # closing up: the tarp pulled down, its rustle running along and a last flap
			var rustle := Synth.shaped(Synth.noise_band(1.6, rng, 250.0, 3500.0), [[0.0, 0.0], [0.2, 0.8], [1.2, 1.0], [1.6, 0.0]])
			return Synth.in_tent(Synth.add(rustle, KitSounds.make("kit_tarp"), 1.4, 0.6))
	return PackedFloat32Array([0.0, 0.0])
