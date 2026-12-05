extends GdUnitTestSuite
## Tests for the sound recorder (scripts/bar/sound_recorder.gd): the game's own sound kept beside
## the recorder's frames, the last seconds of it, for a shared moment's video; and each replay beat
## given the stretch its own frames were heard in (scripts/bar/replays.gd's sound_of, mark_heard).
## The tests have no real sound (headless): samples are handed in as the capture would.

const SoundRecorder = preload("res://scripts/bar/sound_recorder.gd")
const ReplaysPart = preload("res://scripts/bar/replays.gd")
const Replays = preload("res://scripts/rules/replays.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")


func _heard(rate: float = 1000.0) -> SoundRecorder:
	var heard := SoundRecorder.new()
	heard.rate = rate
	return heard


## A chunk of samples each its own time's value (k: its first sample's number), as heard by at.
func _chunk(first: int, count: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in count:
		out.append(Vector2((first + k) / 100000.0, -(first + k) / 100000.0))
	return out


func test_the_last_seconds_kept_the_oldest_let_go() -> void:
	var heard := _heard()
	for second in 12:
		heard.keep(_chunk(second * 1000, 1000), second + 1.0)  # (a second a chunk, at 1000 a second)
	assert_float(float(heard.chunks[0]["at"])).is_greater_equal(12.0 - SoundRecorder.SECONDS)
	assert_int(heard.chunks.size()).is_less_equal(ceili(SoundRecorder.SECONDS) + 1)
	heard.keep(PackedVector2Array(), 13.0)  # (nothing heard: nothing kept)
	assert_int(int(heard.counts["samples"])).is_equal(12000)


func test_a_span_is_what_was_heard_then_and_silence_where_nothing_was() -> void:
	var heard := _heard()
	heard.keep(_chunk(0, 1000), 1.0)  # (samples 0..999 heard from 0 to 1 s)
	heard.keep(_chunk(1000, 1000), 2.0)
	var got := heard.span(0.5, 1.5)
	assert_int(got.size()).is_equal(1000)
	assert_float(got[0].x).is_equal_approx(500 / 100000.0, 0.00001)  # (the sample heard at 0.5 s)
	assert_float(got[999].x).is_equal_approx(1499 / 100000.0, 0.00001)  # (across the two chunks)
	var later := heard.span(1.5, 2.5)
	assert_object(later[700]).is_equal(Vector2.ZERO)  # (after the last: silence)


func test_samples_as_a_16_bit_wav() -> void:
	var pcm := SoundRecorder.pcm16(PackedVector2Array([Vector2(1.0, -1.0), Vector2(0.5, 0.0), Vector2(2.0, -2.0)]))
	assert_int(pcm.size()).is_equal(12)  # (2 bytes, both sides, each)
	assert_int(pcm.decode_s16(0)).is_equal(32767)
	assert_int(pcm.decode_s16(2)).is_equal(-32767)
	assert_int(pcm.decode_s16(8)).is_equal(32767)  # (clipped, never wrapped round)
	var wav := SoundRecorder.as_wav(pcm, 48000)
	assert_bool(wav.stereo).is_true()
	assert_int(wav.mix_rate).is_equal(48000)


func test_each_beat_heard_where_its_own_frames_were() -> void:
	var frames: Array = []
	var stamps := PackedFloat64Array()
	for k in 48:
		frames.append(Image.create(624, 127, false, Image.FORMAT_RGB8))
		stamps.append(50.0 + k / 24.0)
	var heard := _heard(48000.0)
	heard.keep(_chunk(0, 48000 * 3), 50.0 + 2.5)
	var sound := ReplaysPart.sound_of(heard, stamps, 24)
	assert_int((sound["samples"] as PackedVector2Array).size()).is_equal(96000)  # (the 2 seconds the frames were)
	assert_int(int(sound["rate"])).is_equal(48000)
	var beats := Replays.trope_beats("triple", frames, 24, {"mood": "shock"}, Vector2(300, 60), Vector2i(624, 127))
	ReplaysPart.mark_heard(beats, frames, stamps, 24)
	for beat in beats:
		var stretch: Vector2 = beat["heard"]
		assert_float(stretch.x).is_greater_equal(0.0)
		assert_float(stretch.y).is_less_equal(2.0 + 0.001)
		assert_float(stretch.y).is_greater(stretch.x)
	assert_bool(ReplaysPart.sound_of(_heard(), stamps, 24).is_empty()).is_true()  # (nothing heard: none)


func test_the_stream_timed_by_its_own_count_so_chunks_meet() -> void:
	var heard := _heard(1000.0)
	var at := heard.stream_time(100, 10.0)  # (the first: set by the clock)
	assert_float(at).is_equal_approx(10.0, 0.0001)
	assert_float(heard.stream_time(100, 10.13)).is_equal_approx(10.1, 0.0001)  # (read late, a burst: still right after the last)
	assert_float(heard.stream_time(300, 10.33)).is_equal_approx(10.4, 0.0001)
	assert_float(heard.stream_time(100, 12.0)).is_equal_approx(12.0, 0.0001)  # (a long gap: set by the clock again)
	assert_int(int(heard.counts["anchored"])).is_equal(2)


func test_the_front_pair_out_of_surround_speakers() -> void:
	var raw := PackedVector2Array()
	for turn in 2:  # (5.1: the front, the centre and the back pair's 512 each, in turn)
		for pair in 3:
			for k in SoundRecorder.BLOCK:
				raw.append(Vector2(1.0 if pair == 0 else 0.0, turn))
	var front := SoundRecorder.front_of(raw, 3)
	assert_int(front.size()).is_equal(SoundRecorder.BLOCK * 2)
	assert_bool(Array(front).all(func(v): return v.x == 1.0)).is_true()
	assert_object(front[SoundRecorder.BLOCK]).is_equal(Vector2(1.0, 1.0))  # (the second turn's front, after the first's)
	assert_int(SoundRecorder.front_of(raw, 1).size()).is_equal(raw.size())  # (stereo: as it is)


func test_counted_with_the_recorder() -> void:
	var stats := NightStats.new()
	var heard := _heard(1000.0)
	heard.counts = stats.recorder
	heard.counts["pairs"] = 3
	heard.keep(_chunk(0, 1500), heard.stream_time(1500, 5.0))
	assert_str(stats.recorder_text()).contains("its sound: 2 s heard (the front pair of 3), timed afresh 1 times")
