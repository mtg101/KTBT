extends RefCounted
## The sound recorder: the game's own mix, as heard, always the last SECONDS of it, beside the
## recorder's frames (bar/recorder.gd starts and stops it), so a shared moment's video has what was
## heard then: the talk, the music, the stings (the user, 5 Dec: "let's finish the clips with adding
## sound"; remade from the sounds out of their moment it was "just scratches"). A capture effect on
## the Master bus (it hears the mix before Master's mute, so Quiet in the background doesn't silence
## it), read each frame into chunks timed as the frames are (seconds since the game started), the
## oldest let go; the front pair of speakers' only, where there are more (front_of). Nothing without a screen (headless, as the tests run: they give their own).

const DebugLog = preload("res://scripts/debug_log.gd")

const SECONDS := 9.0  # a little over the frames' 8, for the last frame's own sound
const BUFFER := 0.5  # the capture's own buffer (seconds): read every frame, so never full
const BLOCK := 512  # samples the mix makes at a time, for each pair of speakers in turn
const DRIFT := 0.15  # seconds the stream's own count may stray from the clock before it's set again

var rate := 48000.0  # samples a second (the mix's)
var chunks: Array = []  # [{"at": its last sample's time, "samples": PackedVector2Array}], oldest first
var counts := {}
var _capture: AudioEffectCapture
var _on := false
var pairs := 1  # the bus's pairs of speakers (5.1 is 3): each its own capture, all into the one buffer in turn
var _anchor := -1.0  # the stream's first sample's time: each after it a sample's length on, so the chunks meet with no gap
var _total := 0  # samples heard since the anchor


## Starts hearing (nothing without a screen: the tests' headless runs have no real sound).
func start() -> void:
	if DisplayServer.get_name() == "headless":
		return
	rate = AudioServer.get_mix_rate()
	pairs = maxi(AudioServer.get_bus_channels(0), 1)
	counts["pairs"] = pairs
	_capture = AudioEffectCapture.new()
	_capture.buffer_length = BUFFER
	AudioServer.add_bus_effect(0, _capture)
	var tree := Engine.get_main_loop() as SceneTree
	tree.process_frame.connect(_pull)
	_on = true
	DebugLog.say("Recorder", "hearing the game's sound too: %d a second, the last %d seconds%s" % [int(rate), int(SECONDS), (", the front pair of %d" % pairs) if pairs > 1 else ""])


## Stops (the night's over): the capture taken off Master, the sound let go.
func stop() -> void:
	if not _on:
		return
	_on = false
	var tree := Engine.get_main_loop() as SceneTree
	if tree.process_frame.is_connected(_pull):
		tree.process_frame.disconnect(_pull)
	for k in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
		if AudioServer.get_bus_effect(0, k) == _capture:
			AudioServer.remove_bus_effect(0, k)
	chunks.clear()


## Samples heard (at: the time the last of them was, seconds), kept; the oldest let go.
func keep(samples: PackedVector2Array, at: float) -> void:
	if samples.is_empty():
		return
	chunks.append({"at": at, "samples": samples})
	counts["samples"] = int(counts.get("samples", 0)) + samples.size()
	counts["heard_seconds"] = float(counts.get("heard_seconds", 0.0)) + samples.size() / rate
	while not chunks.is_empty() and float(chunks[0]["at"]) < at - SECONDS:
		chunks.pop_front()


## What was heard from one time to another (seconds since the game started), as samples; silence
## where nothing was kept.
func span(from: float, to: float) -> PackedVector2Array:
	var length := maxi(roundi((to - from) * rate), 0)
	var out := PackedVector2Array()
	out.resize(length)
	for chunk in chunks:
		var samples: PackedVector2Array = chunk["samples"]
		var first := float(chunk["at"]) - samples.size() / rate  # (its first sample's time)
		var place := roundi((first - from) * rate)  # (where it falls in out)
		var a := maxi(0, -place)
		var b := mini(samples.size(), length - place)
		for k in range(a, b):
			out[place + k] = samples[k]
	return out


## Samples as a WAV's data: 16-bit, both sides interleaved.
static func pcm16(samples: PackedVector2Array) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(samples.size() * 4)
	for k in samples.size():
		out.encode_s16(k * 4, clampi(roundi(samples[k].x * 32767.0), -32768, 32767))
		out.encode_s16(k * 4 + 2, clampi(roundi(samples[k].y * 32767.0), -32768, 32767))
	return out


## 16-bit samples (pcm16's) as a sound, to write out for ffmpeg.
static func as_wav(pcm: PackedByteArray, sample_rate: int) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = sample_rate
	wav.data = pcm
	return wav


func _pull() -> void:
	if not _on or _capture == null:
		return
	var group := BLOCK * pairs
	@warning_ignore("integer_division")
	var n := (_capture.get_frames_available() / group) * group  # (whole turns only, so the pairs stay in step)
	if n > 0:
		var front := front_of(_capture.get_buffer(n), pairs)
		keep(front, stream_time(front.size(), Time.get_ticks_usec() / 1000000.0))


## The front pair's sound out of the capture's (each pair's BLOCK in turn: with 5.1 speakers, the
## front, the centre and the back's, 5 Dec; the game's sound is all in the front pair).
static func front_of(raw: PackedVector2Array, speaker_pairs: int) -> PackedVector2Array:
	if speaker_pairs <= 1:
		return raw
	var out := PackedVector2Array()
	for at in range(0, raw.size(), BLOCK * speaker_pairs):
		out.append_array(raw.slice(at, at + BLOCK))
	return out


## When the last of n more samples was heard (now: the clock as they're read): the stream timed by
## its own count of samples, not by when they're read (they come in bursts: timed by the clock
## they overlapped and left gaps, a click at each, 5 Dec); set by the clock again past DRIFT.
func stream_time(n: int, now: float) -> float:
	_total += n
	if _anchor < 0.0 or absf(_anchor + _total / rate - now) > DRIFT:
		_anchor = now - _total / rate
		counts["anchored"] = int(counts.get("anchored", 0)) + 1
	return _anchor + _total / rate
