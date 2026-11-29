extends RefCounted
## The kit: the building blocks the game's sounds are made of, all in code (sound step 1a,
## SOUND.md). Each sound is a short recipe of these: noise shaped and filtered (rain, a
## shutter, a tarp snapping, whispers), a plucked string (Karplus-Strong: the gayageum,
## pizzicato, a harp), bells and chimes (FM: phones, a till, a gong, a quiz's ding-dong), a
## voice's vowels (formants: a gasp, an "oh?", a crow's caw, a tipsy singer), a buzzing motor
## (a phone vibrating on wood), a little sequencer (notes to a tune, for ringtones and
## jingles), and places to hear it from (through a phone's speaker, on a TV, across the
## street, in the tent). A sound is a PackedFloat32Array of samples at RATE, made with these
## and turned into something playable with finish(). Ambience.make and the kit's try-outs
## (kit_sounds.gd) use it; nothing here plays anything.
##
## Everything is static: `const Synth = preload("res://scripts/sound/synth.gd")`, then
## `Synth.pluck(392.0, 1.5, rng)`. Randomness always comes from the rng passed in, so a
## sound comes out the same every time it's made (seeded by its name).

const RATE := 22050
const NYQUIST := RATE * 0.45  # the highest a filter's corner goes (just under half the rate)

## Each vowel's first three formants (Hz), a man's voice; a higher voice scales them up.
const VOWELS := {
	"a": [730.0, 1090.0, 2440.0], "e": [530.0, 1840.0, 2480.0], "i": [270.0, 2290.0, 3010.0],
	"o": [570.0, 840.0, 2410.0], "u": [300.0, 870.0, 2240.0], "eo": [600.0, 1000.0, 2500.0],
	"eu": [350.0, 1400.0, 2400.0],  # ㅡ, the Korean "eu"
}
const FORMANT_WIDTHS := [90.0, 110.0, 170.0]  # each formant's bandwidth (Hz)
const FORMANT_LEVELS := [1.0, 0.5, 0.25]

const NOTES := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


# --- Lengths and silence -----------------------------------------------------------------

static func seconds(secs: float) -> int:
	return maxi(1, roundi(secs * RATE))


static func silence(secs: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(seconds(secs))
	return out


static func length_of(x: PackedFloat32Array) -> float:
	return float(x.size()) / RATE


# --- Noise -----------------------------------------------------------------------------

static func white(n: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = rng.randf_range(-1.0, 1.0)
	return out


## Deep, rumbly noise.
static func brown(n: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	for i in n:
		y = y * 0.995 + rng.randf_range(-1.0, 1.0) * 0.05
		out[i] = y
	return out


## Noise between two pitches, secs long (wind's whoosh, a shutter's click, a tarp's snap).
static func noise_band(secs: float, rng: RandomNumberGenerator, low_hz: float, high_hz: float) -> PackedFloat32Array:
	return band(white(seconds(secs), rng), low_hz, high_hz)


## Little bursts of noise at random (raindrops): count of them, each length samples long.
static func drops(n: int, rng: RandomNumberGenerator, count: float, length: int, quiet: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	for _drop in roundi(count):
		var start := rng.randi_range(0, n - length - 1)
		var amp := rng.randf_range(quiet, 1.0)
		for j in length:
			out[start + j] += rng.randf_range(-1.0, 1.0) * amp * exp(-4.0 * j / length)
	return out


## A talking voice's loudness over time: syllables, little gaps, and pauses between phrases.
static func syllables(n: int, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var at := rng.randi_range(0, roundi(RATE * 0.5))
	while at < n:
		if rng.randf() < 0.15:
			at += roundi(rng.randf_range(0.4, 1.2) * RATE)  # a pause
			continue
		var length := roundi(rng.randf_range(0.08, 0.25) * RATE)
		var amp := rng.randf_range(0.5, 1.0)
		for j in length:
			if at + j < n:
				out[at + j] = amp * pow(sin(PI * j / length), 2.0)
		at += length + roundi(rng.randf_range(0.02, 0.08) * RATE)
	return out


# --- Filters ---------------------------------------------------------------------------

## A gentle (one-pole) low-pass: everything above hz softened.
static func low(x: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var a := exp(-TAU * minf(hz, NYQUIST) / RATE)
	var out := PackedFloat32Array()
	out.resize(x.size())
	var y := 0.0
	for i in x.size():
		y = (1.0 - a) * x[i] + a * y
		out[i] = y
	return out


static func high(x: PackedFloat32Array, hz: float) -> PackedFloat32Array:
	var lowered := low(x, hz)
	for i in x.size():
		lowered[i] = x[i] - lowered[i]
	return lowered


static func band(x: PackedFloat32Array, low_hz: float, high_hz: float) -> PackedFloat32Array:
	return low(high(x, low_hz), high_hz)


## A sharper filter (a biquad, as the textbook's): kind "low", "high" or "band" (a peak at hz,
## q wide: a high q rings like a struck thing). Used for speakers' edges and resonances.
static func biquad(x: PackedFloat32Array, kind: String, hz: float, q: float = 0.707) -> PackedFloat32Array:
	var w0 := TAU * clampf(hz, 10.0, NYQUIST) / RATE
	var cw := cos(w0)
	var alpha := sin(w0) / (2.0 * maxf(q, 0.05))
	var b0 := alpha
	var b1 := 0.0
	var b2 := -alpha
	match kind:
		"low":
			b0 = (1.0 - cw) / 2.0
			b1 = 1.0 - cw
			b2 = b0
		"high":
			b0 = (1.0 + cw) / 2.0
			b1 = -(1.0 + cw)
			b2 = b0
	var a0 := 1.0 + alpha
	var a1 := -2.0 * cw
	var a2 := 1.0 - alpha
	var out := PackedFloat32Array()
	out.resize(x.size())
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in x.size():
		var y := (b0 * x[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1
		x1 = x[i]
		y2 = y1
		y1 = y
		out[i] = y
	return out


## Soft saturation (a small speaker pushed, a tipsy voice's edge): drive 1 is barely any.
static func clip(x: PackedFloat32Array, drive: float) -> PackedFloat32Array:
	var y := normalized(x)
	var top := tanh(drive)
	for i in y.size():
		y[i] = tanh(y[i] * drive) / top
	return y


# --- Levels and putting sounds together -----------------------------------------------

static func rectify(x: PackedFloat32Array) -> PackedFloat32Array:
	for i in x.size():
		x[i] = absf(x[i])
	return x


static func scale(x: PackedFloat32Array, by: float) -> PackedFloat32Array:
	for i in x.size():
		x[i] *= by
	return x


static func mix(a: PackedFloat32Array, a_level: float, b: PackedFloat32Array, b_level: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(maxi(a.size(), b.size()))
	for i in a.size():
		out[i] = a[i] * a_level
	for i in b.size():
		out[i] += b[i] * b_level
	return out


## x laid into `into` from at_secs on (into grows to fit), at level.
static func add(into: PackedFloat32Array, x: PackedFloat32Array, at_secs: float = 0.0, level: float = 1.0) -> PackedFloat32Array:
	var start := maxi(0, roundi(at_secs * RATE))
	if into.size() < start + x.size():
		into.resize(start + x.size())
	for i in x.size():
		into[start + i] += x[i] * level
	return into


## Sounds one after another.
static func concat(parts: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for part in parts:
		out.append_array(part)
	return out


static func peak(x: PackedFloat32Array) -> float:
	var top := 0.0
	for v in x:
		top = maxf(top, absf(v))
	return top


static func rms(x: PackedFloat32Array, from_secs: float = 0.0, to_secs: float = INF) -> float:
	var start := clampi(roundi(from_secs * RATE), 0, x.size())
	var stop := clampi(roundi(minf(to_secs, length_of(x)) * RATE), start, x.size())
	if stop <= start:
		return 0.0
	var total := 0.0
	for i in range(start, stop):
		total += x[i] * x[i]
	return sqrt(total / (stop - start))


static func normalized(x: PackedFloat32Array, to: float = 1.0) -> PackedFloat32Array:
	var top := peak(x)
	var out := x.duplicate()
	if top > 0.0:
		for i in out.size():
			out[i] = out[i] / top * to
	return out


# --- Envelopes -------------------------------------------------------------------------

## A loudness over time from points [[seconds, level], ...]: straight lines between them,
## the last level held to the end. n samples long.
static func envelope(n: int, points: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var k := 0
	var first := float(points[0][0])
	for i in n:
		var t := float(i) / RATE
		while k < points.size() - 1 and t >= float(points[k + 1][0]):
			k += 1
		if t <= first:
			out[i] = float(points[0][1])
		elif k >= points.size() - 1:
			out[i] = float(points[points.size() - 1][1])
		else:
			var t0 := float(points[k][0])
			var t1 := float(points[k + 1][0])
			out[i] = lerpf(float(points[k][1]), float(points[k + 1][1]), (t - t0) / maxf(t1 - t0, 0.000001))
	return out


## x with its loudness shaped by points (as envelope's).
static func shaped(x: PackedFloat32Array, points: Array) -> PackedFloat32Array:
	var env := envelope(x.size(), points)
	var out := x.duplicate()
	for i in out.size():
		out[i] *= env[i]
	return out


## A quick rise (attack) and a fade at the end (release), so nothing starts or stops with a click.
static func faded(x: PackedFloat32Array, attack: float = 0.005, release: float = 0.02) -> PackedFloat32Array:
	var out := x.duplicate()
	var a := mini(seconds(attack), out.size())
	var r := mini(seconds(release), out.size())
	for i in a:
		out[i] *= float(i) / a
	for i in r:
		out[out.size() - 1 - i] *= float(i) / r
	return out


# --- Tones -----------------------------------------------------------------------------

## One cycle of a wave at phase (in cycles): "sine", "triangle", "square" or "saw".
static func wave_at(phase: float, wave: String) -> float:
	var p := fposmod(phase, 1.0)
	match wave:
		"triangle":
			return 4.0 * absf(p - 0.5) - 1.0
		"square":
			return 1.0 if p < 0.5 else -1.0
		"saw":
			return 2.0 * p - 1.0
	return sin(TAU * p)


## A tone gliding from one pitch to another (the same for a steady note), secs long.
static func sweep(from_hz: float, to_hz: float, secs: float, wave: String = "sine") -> PackedFloat32Array:
	var n := seconds(secs)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var u := float(i) / n
		phase += from_hz * pow(to_hz / from_hz, u) / RATE  # (an even glide to the ear)
		out[i] = wave_at(phase, wave)
	return out


static func tone(hz: float, secs: float, wave: String = "sine") -> PackedFloat32Array:
	return sweep(hz, hz, secs, wave)


## A plucked string (Karplus-Strong): a burst of noise going round a loop as long as one
## cycle of the note, softened each time round, so it rings and dies away as a string does.
## brightness 0 to 1 (a dull thumb to a bright pick); sustain near 1 rings longer.
static func pluck(hz: float, secs: float, rng: RandomNumberGenerator, brightness: float = 0.5, sustain: float = 0.996) -> PackedFloat32Array:
	var period := maxi(2, roundi(RATE / hz))
	var loop := low(white(period, rng), 1500.0 + 8000.0 * brightness)
	loop = normalized(loop)
	var stretch := 0.5 - 0.3 * clampf(brightness, 0.0, 1.0)
	var n := seconds(secs)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var at := i % period
		var here := loop[at]
		out[i] = here
		loop[at] = sustain * ((1.0 - stretch) * here + stretch * loop[(at + 1) % period])
	return faded(out, 0.001, 0.03)


## A bell or chime (FM: one tone wobbling another's pitch): ratio sets the kind of metal
## (whole numbers a chime, 1.4 a gong, 3.5 a small bell), index how clangy the strike is,
## decay how fast it dies (per second).
static func bell(hz: float, secs: float, ratio: float = 2.0, index: float = 2.0, decay: float = 3.0) -> PackedFloat32Array:
	var n := seconds(secs)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var bright := index * exp(-t * decay * 1.5)
		out[i] = sin(TAU * hz * t + bright * sin(TAU * hz * ratio * t)) * exp(-t * decay)
	return faded(out, 0.002, 0.05)


## A voice: a buzz at the voice's pitch through the vowel's formants, the pitch gliding from
## pitch_from to pitch_to and the vowel from one to another (VOWELS), with breath (0 none, 1
## a whisper: noise only). size scales the formants (1 a man, about 1.2 a woman, 1.4 a child
## or a bird). The loudness is flat: shape it after.
static func voice(secs: float, pitch_from: float, pitch_to: float, vowel_from: String, vowel_to: String,
		rng: RandomNumberGenerator, breath: float = 0.05, size: float = 1.0, vibrato: float = 0.0) -> PackedFloat32Array:
	var n := seconds(secs)
	var out := PackedFloat32Array()
	out.resize(n)
	var f_from: Array = VOWELS.get(vowel_from, VOWELS["a"])
	var f_to: Array = VOWELS.get(vowel_to, VOWELS["a"])
	var phase := 0.0
	var ys := [[0.0, 0.0], [0.0, 0.0], [0.0, 0.0]]
	var buzz_prev := 0.0
	for i in n:
		var u := float(i) / n
		var t := float(i) / RATE
		var hz := pitch_from * pow(pitch_to / pitch_from, u) * (1.0 + vibrato * sin(TAU * 5.5 * t))
		phase += hz / RATE
		# The glottis: a saw softened a little (a raw saw is all edge).
		var buzz := wave_at(phase, "saw")
		buzz = 0.6 * buzz + 0.4 * buzz_prev
		buzz_prev = buzz
		var source := buzz * (1.0 - breath) + rng.randf_range(-1.0, 1.0) * breath
		var sample := 0.0
		for f in 3:
			var centre := minf(lerpf(float(f_from[f]), float(f_to[f]), u) * size, NYQUIST)
			var r := exp(-PI * float(FORMANT_WIDTHS[f]) * (1.0 + 2.0 * breath) / RATE)  # (breath's formants are wider)
			var a1 := -2.0 * r * cos(TAU * centre / RATE)
			var a2 := r * r
			var y: float = (1.0 - r) * source - a1 * float(ys[f][0]) - a2 * float(ys[f][1])
			ys[f][1] = ys[f][0]
			ys[f][0] = y
			sample += y * float(FORMANT_LEVELS[f])
		out[i] = sample
	return faded(normalized(out), 0.01, 0.03)


## A buzzing motor (a phone vibrating): hz the buzz, in pulses pulse_on long with pulse_off
## between, `pulses` of them; on wood, the counter rattles along with it.
static func motor(hz: float, rng: RandomNumberGenerator, pulses: int = 2, pulse_on: float = 0.4,
		pulse_off: float = 0.4, on_wood: bool = true) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for pulse in pulses:
		var n := seconds(pulse_on)
		var buzz := PackedFloat32Array()
		buzz.resize(n)
		var phase := 0.0
		for i in n:
			var t := float(i) / RATE
			var spin := hz * (1.0 - 0.3 * exp(-t / 0.03))  # the motor spinning up
			phase += spin / RATE
			var s := sin(TAU * phase)
			var rattle := rng.randf_range(-1.0, 1.0) * pow(maxf(0.0, s), 8.0)
			buzz[i] = 0.6 * s + 0.25 * sin(2.0 * TAU * phase) + 0.15 * wave_at(phase, "square") + 0.5 * rattle
		buzz = faded(buzz, 0.01, 0.02)
		out.append_array(buzz)
		if pulse < pulses - 1:
			out.append_array(silence(pulse_off))
	if on_wood:
		out = mix(out, 0.7, biquad(out, "band", hz * 2.1, 6.0), 0.5)
		out = mix(out, 1.0, biquad(band(out, 800.0, 4000.0), "band", 1900.0, 3.0), 0.3)
	return out


# --- The sequencer: notes to a tune --------------------------------------------------------

## A note's pitch: "A4" (440), "C#5", "Bb3"; a number is taken as Hz.
static func note_hz(note: Variant) -> float:
	if note is float or note is int:
		return float(note)
	var spelled := str(note)
	var semis: int = NOTES.get(spelled.substr(0, 1).to_upper(), 9)
	var rest := spelled.substr(1)
	while rest.begins_with("#") or rest.begins_with("b"):
		semis += 1 if rest.begins_with("#") else -1
		rest = rest.substr(1)
	var octave := int(rest) if rest.is_valid_int() else 4
	return 440.0 * pow(2.0, (semis - 9 + 12 * (octave - 4)) / 12.0)


## A tune: notes [[note, beats], ...] ("-" a rest; an Array of notes a chord; a third item a
## level), at tempo beats a minute, each note made by play (a Callable taking Hz and the
## note's length in seconds, returning its samples: it may ring on past its beat).
static func sequence(notes: Array, tempo: float, play: Callable) -> PackedFloat32Array:
	var beat := 60.0 / tempo
	var out := PackedFloat32Array()
	var at := 0.0
	for each in notes:
		var beats := float(each[1])
		var level := float(each[2]) if each.size() > 2 else 1.0
		var chord: Array = [each[0]]
		if each[0] is Array:
			chord = each[0]
		for note in chord:
			if str(note) != "-":
				out = add(out, play.call(note_hz(note), beats * beat), at, level / chord.size())
		at += beats * beat
	if out.size() < seconds(at):
		out.resize(seconds(at))
	return out


## When each note of a tune starts (seconds), for checking a jingle's in time.
static func onsets(notes: Array, tempo: float) -> Array:
	var times := []
	var at := 0.0
	for each in notes:
		if str(each[0]) != "-":
			times.append(at)
		at += float(each[1]) * 60.0 / tempo
	return times


# --- Places: where it's heard from ----------------------------------------------------------

## A room: Schroeder's reverb (four echoing loops and two smearers). room 0 to 1 (a booth to a
## hall), wet how much of it is heard; the sound grows by the room's tail.
static func reverb(x: PackedFloat32Array, room: float, wet: float, predelay: float = 0.0) -> PackedFloat32Array:
	var tail := seconds(0.2 + 1.8 * room + predelay)
	var dry := x.duplicate()
	dry.resize(x.size() + tail)
	var lag := seconds(predelay) if predelay > 0.0 else 0
	var into := PackedFloat32Array()
	into.resize(dry.size())
	for i in dry.size():
		into[i] = dry[i - lag] if i >= lag else 0.0
	var feedback := 0.7 + 0.25 * clampf(room, 0.0, 1.0)
	var stretch := 0.5 + room
	var wet_sum := PackedFloat32Array()
	wet_sum.resize(dry.size())
	for ms in [29.7, 37.1, 41.1, 43.7]:
		var d := maxi(1, roundi(ms * stretch * RATE / 1000.0))
		var buf := PackedFloat32Array()
		buf.resize(d)
		var damp := 0.0
		for i in into.size():
			var at := i % d
			var echo := buf[at]
			damp = echo * 0.6 + damp * 0.4  # (each echo a little duller)
			buf[at] = into[i] + damp * feedback
			wet_sum[i] += echo * 0.25
	for spec in [[5.0, 0.7], [1.7, 0.7]]:
		var d := maxi(1, roundi(float(spec[0]) * RATE / 1000.0))
		var g := float(spec[1])
		var buf := PackedFloat32Array()
		buf.resize(d)
		for i in wet_sum.size():
			var at := i % d
			var held := buf[at]
			var v := wet_sum[i] + held * g
			buf[at] = v
			wet_sum[i] = held - g * v
	return mix(dry, 1.0 - wet * 0.5, wet_sum, wet)


## Through a phone's little speaker: nothing low, nothing high, a honk in the middle, pushed.
static func through_phone(x: PackedFloat32Array) -> PackedFloat32Array:
	var y := biquad(biquad(x, "high", 450.0, 0.9), "high", 450.0, 0.9)
	y = biquad(biquad(y, "low", 3400.0, 0.9), "low", 3400.0, 0.9)
	y = mix(y, 1.0, biquad(y, "band", 1800.0, 2.0), 0.6)
	return clip(y, 2.5)


## On a TV in a small room: a thin speaker (little bass) and the room around it.
static func on_tv(x: PackedFloat32Array) -> PackedFloat32Array:
	var y := biquad(biquad(x, "high", 140.0, 0.8), "low", 7000.0, 0.8)
	return reverb(clip(y, 1.4), 0.2, 0.15)


## Across the street: the highs lost on the way, the buildings answering, quieter than it was
## (finish() brings every sound to the same peak: its loudness is its level in the tables).
static func across_street(x: PackedFloat32Array) -> PackedFloat32Array:
	var y := biquad(biquad(x, "low", 1100.0, 0.7), "low", 1100.0, 0.7)
	y = add(y, low(y, 700.0), 0.12, 0.3)  # (an echo off the building opposite)
	return reverb(y, 0.75, 0.5, 0.04)


## In the tent: a small space under a tarp, a little warmth, a short room.
static func in_tent(x: PackedFloat32Array) -> PackedFloat32Array:
	var y := mix(x, 1.0, biquad(x, "band", 250.0, 0.8), 0.25)
	return reverb(y, 0.12, 0.18)


# --- Playable ---------------------------------------------------------------------------

## Into a playable sound: loops get their end faded into their start so they join up
## without a click, and everything's brought to the same peak.
static func finish(x: PackedFloat32Array, loop: bool, crossfade: float = 0.3) -> AudioStreamWAV:
	if x.size() < 2:
		x = PackedFloat32Array([0.0, 0.0])
	if loop:
		var fade := mini(roundi(crossfade * RATE), x.size() >> 1)
		var length := x.size() - fade
		for i in fade:
			var t := float(i) / fade
			x[i] = x[i] * t + x[length + i] * (1.0 - t)
		x.resize(length)
	var top := maxf(peak(x), 0.0001)
	var data := PackedByteArray()
	data.resize(x.size() * 2)
	for i in x.size():
		data.encode_s16(i * 2, clampi(roundi(x[i] / top * 0.9 * 32767.0), -32768, 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = x.size()
	return stream


## A playable sound's samples again (mono, 16-bit, as finish makes them), for checking it.
static func samples_of(stream: AudioStreamWAV) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var data := stream.data
	out.resize(data.size() >> 1)
	for i in out.size():
		out[i] = data.decode_s16(i * 2) / 32768.0
	return out


# --- Checking a sound (the tests, and the night's notes) -------------------------------------

## The pitch heard at a moment (Hz), by how the wave lines up with itself a cycle later,
## looking between min_hz and max_hz; 0 if nothing there repeats.
static func pitch_of(x: PackedFloat32Array, at_secs: float = 0.0, min_hz: float = 60.0, max_hz: float = 1500.0) -> float:
	var window := 2048
	var start := clampi(roundi(at_secs * RATE), 0, maxi(0, x.size() - window))
	var shortest := maxi(2, floori(RATE / max_hz))
	var longest := mini((window >> 1), ceili(RATE / min_hz))
	var best_lag := 0
	var best := 0.0
	var energy := 0.0
	for i in (window >> 1):
		if start + i < x.size():
			energy += x[start + i] * x[start + i]
	if energy <= 0.0:
		return 0.0
	var scores := PackedFloat32Array()
	scores.resize(longest + 2)
	for lag in range(shortest, longest + 1):
		var total := 0.0
		for i in (window >> 1):
			if start + i + lag < x.size():
				total += x[start + i] * x[start + i + lag]
		scores[lag] = total / energy
	# The first strong peak, not the biggest (which can be a cycle later: an octave down).
	var strongest := 0.0
	for lag in range(shortest, longest + 1):
		strongest = maxf(strongest, scores[lag])
	if strongest < 0.3:
		return 0.0
	for lag in range(shortest + 1, longest):
		if scores[lag] >= 0.85 * strongest and scores[lag] >= scores[lag - 1] and scores[lag] >= scores[lag + 1]:
			best_lag = lag
			best = scores[lag]
			break
	if best_lag == 0:
		return 0.0
	# Between samples: a parabola through the peak and its neighbours.
	var before := scores[best_lag - 1]
	var after := scores[best_lag + 1]
	var bend := (before - after) / (2.0 * (before - 2.0 * best + after)) if (before - 2.0 * best + after) != 0.0 else 0.0
	return RATE / (best_lag + clampf(bend, -0.5, 0.5))
