extends GdUnitTestSuite
## Tests for scripts/sound/synth.gd, the kit sounds are made from, and kit_sounds.gd, its
## try-outs: each building block measured as what it's meant to be (a string at its note, a
## bell's pitch, a voice rising, a phone's buzz in its pulses, a tune in time, a phone's
## speaker leaving no bass), since nobody listens to them (tools/check_sounds.py does the
## same on the WAVs).

const Synth = preload("res://scripts/sound/synth.gd")
const KitSounds = preload("res://scripts/sound/kit_sounds.gd")


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	return rng


## A plucked string sounds at its note and dies away; a bell and a tone are at theirs; the
## sequencer's notes are named as a musician would.
func test_strings_bells_and_tones_are_at_their_notes() -> void:
	var string := Synth.pluck(392.0, 1.5, _rng())
	assert_float(Synth.pitch_of(string, 0.05)).is_equal_approx(392.0, 8.0)
	assert_bool(Synth.rms(string, 0.0, 0.2) > 2.0 * Synth.rms(string, 1.0, 1.4)).is_true()  # (it rings, then fades)
	assert_float(Synth.pitch_of(Synth.tone(440.0, 0.5), 0.1)).is_equal_approx(440.0, 4.0)
	assert_float(Synth.pitch_of(Synth.bell(659.3, 1.0, 2.0, 1.2, 2.0), 0.05)).is_equal_approx(659.3, 13.0)
	assert_float(Synth.note_hz("A4")).is_equal_approx(440.0, 0.01)
	assert_float(Synth.note_hz("C5")).is_equal_approx(523.25, 0.05)
	assert_float(Synth.note_hz("C#5")).is_equal_approx(554.37, 0.05)
	assert_float(Synth.note_hz("Bb3")).is_equal_approx(233.08, 0.05)
	assert_float(Synth.note_hz(200.0)).is_equal(200.0)


## A voice glides where it's told, and is at its pitch; a whisper (all breath) isn't.
func test_a_voice_rises_and_a_whisper_is_breath() -> void:
	var oh := Synth.voice(0.5, 170.0, 290.0, "o", "o", _rng())
	var early := Synth.pitch_of(oh, 0.05)
	var late := Synth.pitch_of(oh, 0.35)
	assert_bool(early > 150.0 and late > early * 1.3).override_failure_message("oh? goes %.0f to %.0fHz" % [early, late]).is_true()
	assert_float(Synth.pitch_of(Synth.voice(0.5, 200.0, 200.0, "a", "a", _rng(), 0.0), 0.1)).is_equal_approx(200.0, 6.0)
	var whisper := Synth.pitch_of(Synth.voice(0.5, 200.0, 200.0, "a", "a", _rng(), 1.0), 0.1)
	assert_bool(absf(whisper - 200.0) > 20.0).override_failure_message("a whisper reads as %.0fHz" % whisper).is_true()


## A phone vibrating: 200Hz, in pulses with real gaps between.
func test_a_buzz_comes_in_pulses() -> void:
	var buzz := Synth.motor(200.0, _rng(), 2, 0.4, 0.4)
	assert_float(Synth.length_of(buzz)).is_equal_approx(1.2, 0.01)
	assert_float(Synth.pitch_of(buzz, 0.15, 100.0, 400.0)).is_equal_approx(200.0, 8.0)
	assert_bool(Synth.rms(buzz, 0.1, 0.3) > 10.0 * Synth.rms(buzz, 0.5, 0.7)).is_true()  # (on, then off)
	assert_bool(Synth.rms(buzz, 0.9, 1.1) > 10.0 * Synth.rms(buzz, 0.5, 0.7)).is_true()


## The sequencer plays each note on its beat, and a rest is quiet.
func test_the_sequencer_keeps_time() -> void:
	var starts := Synth.onsets(KitSounds.JINGLE, KitSounds.JINGLE_TEMPO)
	var wanted := [0.0, 0.2, 0.4, 0.6, 0.7, 0.8]
	assert_int(starts.size()).is_equal(wanted.size())
	for i in wanted.size():
		assert_float(float(starts[i])).is_equal_approx(float(wanted[i]), 0.001)
	var tune := Synth.sequence([["A4", 1.0], ["-", 1.0], ["E5", 1.0]], 60.0, func(hz, secs): return Synth.tone(hz, secs))
	assert_float(Synth.length_of(tune)).is_equal_approx(3.0, 0.01)
	assert_float(Synth.pitch_of(tune, 0.2)).is_equal_approx(440.0, 5.0)
	assert_float(Synth.rms(tune, 1.1, 1.9)).is_equal(0.0)  # (the rest)
	assert_float(Synth.pitch_of(tune, 2.2)).is_equal_approx(659.3, 8.0)
	var chord := Synth.sequence([[["C4", "E4", "G4"], 1.0]], 60.0, func(hz, secs): return Synth.tone(hz, secs))
	assert_bool(Synth.peak(chord) <= 1.0).is_true()  # (a chord's notes share the level)


## Each place takes away what it should: a phone's speaker the bass, the street the highs.
func test_places_change_what_you_hear() -> void:
	var noise := Synth.white(Synth.seconds(1.0), _rng())
	var bass_in := Synth.rms(Synth.low(Synth.low(noise, 150.0), 150.0)) / Synth.rms(noise)
	var phone := Synth.through_phone(noise)
	assert_bool(Synth.rms(Synth.low(Synth.low(phone, 150.0), 150.0)) / Synth.rms(phone) < bass_in * 0.5).is_true()
	var treble_in := Synth.rms(Synth.high(Synth.high(noise, 3000.0), 3000.0)) / Synth.rms(noise)
	var street := Synth.across_street(noise)
	assert_bool(Synth.rms(Synth.high(Synth.high(street, 3000.0), 3000.0)) / Synth.rms(street) < treble_in * 0.3).is_true()
	assert_bool(Synth.length_of(street) > 1.5).is_true()  # (the buildings answering)
	assert_bool(Synth.length_of(Synth.in_tent(noise)) > 1.0).is_true()
	assert_bool(Synth.length_of(Synth.on_tv(noise)) > 1.0).is_true()


## Made playable and read back: brought to the same peak, a loop joined and marked.
func test_finished_sounds_play_and_loop() -> void:
	var stream := Synth.finish(Synth.scale(Synth.tone(300.0, 1.0), 0.2), false)
	assert_float(Synth.peak(Synth.samples_of(stream))).is_equal_approx(0.9, 0.01)
	assert_float(stream.get_length()).is_equal_approx(1.0, 0.01)
	var loop := Synth.finish(Synth.white(Synth.seconds(2.0), _rng()), true)
	assert_int(loop.loop_mode).is_equal(AudioStreamWAV.LOOP_FORWARD)
	assert_float(loop.get_length()).is_equal_approx(1.7, 0.01)  # (its last 0.3s faded into its start)
	assert_int(Synth.envelope(Synth.seconds(1.0), [[0.0, 0.0], [0.5, 1.0]]).size()).is_equal(Synth.RATE)
	assert_float(Synth.envelope(Synth.seconds(1.0), [[0.0, 0.0], [0.5, 1.0]])[Synth.seconds(0.25)]).is_equal_approx(0.5, 0.01)
	assert_int(Ambience.RATE).is_equal(Synth.RATE)


## Every try-out is made the same every time, as long as it should be, and the ones with a
## pitch or a rhythm measure as kit_sounds.gd says.
func test_the_kits_try_outs_measure_as_they_should() -> void:
	for sound in KitSounds.SOUNDS:
		assert_bool(KitSounds.EXPECT.has(sound)).override_failure_message("%s has no EXPECT" % sound).is_true()
		var x := KitSounds.make(sound)
		var span: Array = KitSounds.EXPECT[sound]["seconds"]
		assert_bool(Synth.length_of(x) >= float(span[0]) and Synth.length_of(x) <= float(span[1])).override_failure_message("%s is %.2fs long" % [sound, Synth.length_of(x)]).is_true()
		assert_bool(Synth.peak(x) > 0.0 and is_finite(Synth.peak(x))).override_failure_message("%s is silent or broken" % sound).is_true()
		for each in KitSounds.EXPECT[sound].get("pitch", []):
			var hz := Synth.pitch_of(x, float(each[0]))
			assert_float(hz).override_failure_message("%s at %.2fs: %.1fHz" % [sound, each[0], hz]).is_equal_approx(float(each[1]), float(each[1]) * 0.04)
	assert_array(KitSounds.make("kit_buzz")).is_equal(KitSounds.make("kit_buzz"))  # (the same every time)
