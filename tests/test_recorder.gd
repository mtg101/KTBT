extends GdUnitTestSuite
## Tests for the recorder (scripts/bar/recorder.gd): the stage's last 8 seconds kept as frames,
## for the instant replays. Headless there's no screen, so these hand it made-up frames.

const Recorder = preload("res://scripts/bar/recorder.gd")
const NightStats = preload("res://scripts/bar/night_stats.gd")
const Snapshots = preload("res://scripts/bar/snapshots.gd")


func _frame(shade: float = 0.0) -> Image:
	var image := Image.create(4, 2, false, Image.FORMAT_RGBA8)
	image.fill(Color(shade, shade, shade))
	return image


func test_the_frames_are_the_art_s_own_pixels() -> void:
	assert_that(Recorder.size_for(Vector2(1872, 380))).is_equal(Vector2i(624, 127))
	assert_that(Recorder.size_for(Vector2(9, 6))).is_equal(Vector2i(3, 2))


func test_it_holds_the_last_8_seconds() -> void:
	var recorder := Recorder.new()
	recorder.fps = 10
	assert_int(Recorder.held_for(10)).is_equal(80)
	for i in 100:
		recorder.keep(_frame(), i / 10.0)
	assert_int(recorder.frames.size()).is_equal(80)
	assert_float(recorder.stamps[0]).is_equal_approx(2.0, 0.001)  # (the oldest let go)
	assert_int(int(recorder.counts["frames"])).is_equal(100)
	assert_int(int(recorder.counts["dropped"])).is_equal(20)
	assert_int(int(recorder.counts["held_bytes"])).is_equal(80 * 4 * 2 * 4)


func test_the_last_seconds_come_back_oldest_first() -> void:
	var recorder := Recorder.new()
	recorder.fps = 10
	for i in 30:
		recorder.keep(_frame(i / 30.0), i / 10.0)
	var clip := recorder.last(1.0)
	assert_int(clip.size()).is_equal(11)  # (2.0 to 2.9 seconds, and the one at 1.9)
	assert_bool(clip[-1] == recorder.frames[-1]).is_true()
	assert_bool(clip[0] == recorder.frames[19]).is_true()
	assert_int(Recorder.new().last(2.0).size()).is_equal(0)


func test_no_screen_no_recording_counted() -> void:
	if Snapshots.can_render():
		return  # (a test for the headless runs: GitHub's runs have a screen, and it'd record)
	var stats := NightStats.new()
	var recorder := Recorder.new()
	recorder.counts = stats.recorder
	var stage := Control.new()
	stage.size = Vector2(1872, 380)
	add_child(stage)
	recorder.start(stage, stage, func(): return [], PackedStringArray(["--recorder-bench"]))
	assert_int(int(stats.recorder["no_screen"])).is_equal(1)
	assert_str(str(stats.recorder["size"])).is_equal("624x127")
	assert_int(stage.get_child_count()).is_equal(0)  # (no camera put in)
	recorder.stop()  # (nothing to stop: fine)
	assert_str(stats.recorder_text()).is_equal("Recorder: off (no screen)")
	stage.free()


func test_the_bench_is_asked_for_on_the_command_line() -> void:
	assert_bool(Recorder.bench_asked(PackedStringArray(["--autoplay=1", "--recorder-bench"]))).is_true()
	assert_bool(Recorder.bench_asked(PackedStringArray(["--autoplay=1"]))).is_false()


func test_the_bench_s_numbers_summed_up() -> void:
	var got := Recorder.summary(PackedFloat32Array([16.0, 17.0, 16.5, 40.0, 16.5]))
	assert_int(int(got["n"])).is_equal(5)
	assert_float(float(got["mean"])).is_equal_approx(21.2, 0.001)
	assert_float(float(got["max"])).is_equal(40.0)
	assert_float(float(got["p95"])).is_equal(40.0)
	assert_int(int(Recorder.summary(PackedFloat32Array())["n"])).is_equal(0)


func test_the_stats_line() -> void:
	var stats := NightStats.new()
	stats.recorder = {"frames": 1240, "size": "624x127", "fps": 12, "readback": "async", "readback_us": 62000, "most_readback_us": 300, "held_bytes": 31876710, "bench": {}}
	assert_str(stats.recorder_text()).is_equal("Recorder: 1240 frames of 624x127 at 12 a second (async), read back 0.05 ms each (most 0.30), 30.4 MB held at most · the bench ran")
	assert_bool(stats.summary({}).has("recorder")).is_true()
