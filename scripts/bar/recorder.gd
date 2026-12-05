extends RefCounted
## The recorder: the stage kept as frames, always the last SECONDS of it, as a dashcam does, for
## the instant replays (PLAN: Instant replays and videos). It's the snapshots' camera kept running
## (bar/snapshots.gd: a SubViewport sharing the window's 2D world, with nothing of the show's on
## it), but at the art's own pixels (each art pixel PIXEL of the screen's: a third the size, nothing
## lost, kept as RGB: 8 seconds about 46 MB) FPS times a second. Each frame is asked for (the
## camera drawn once), then read back after it's drawn: by default asynchronously (the GPU hands
## it over a frame or two later, so the game never waits on it), or synchronously where it can't
## be (a renderer without a RenderingDevice). No screen (headless, as the tests run): nothing.
##
## Its cost is measured as it goes (counts, tonight's stats: frames, read-back time, memory held);
## with --recorder-bench on the command line it cycles through BENCH_MODES instead, a spell each,
## timing the frames with it off and at each rate, and how much each frame differs from the one
## before (the mean, and how many changed past the light's own flicker), and it keeps a second of
## frames at 60, 24 and 12 a second as pictures (logs/recorder/) to look at side by side, to settle FPS.

const DebugLog = preload("res://scripts/debug_log.gd")
const Snapshots = preload("res://scripts/bar/snapshots.gd")
const SoundRecorder = preload("res://scripts/bar/sound_recorder.gd")

const SECONDS := 8.0  # how much is held: the last 8 seconds
const PIXEL := 3  # screen pixels to an art pixel: the frames are at the art's own size
const FPS := 24  # frames a second: slowed to half, still 12 (the bench, 5 Dec: the read-back costs nothing at any rate)
const KEEP_OUT_EVERY := 1.0  # seconds between walks of what's kept out (new bubbles, tags)
## The bench's modes, a spell each in turn: [name, frames a second (0: off), asynchronous].
const BENCH_MODES := [["off", 0, true], ["sync 8", 8, false], ["sync 12", 12, false], ["sync 30", 30, false],
	["async 8", 8, true], ["async 12", 12, true], ["async 24", 24, true], ["async 30", 30, true], ["async 60", 60, true]]
const BENCH_SPELL := 12.0  # seconds a mode
const BENCH_SETTLE := 2.0  # ...the first of them not counted (the change settling)
const MOVED := 0.5  # a frame's mean difference from the one before past this: something moved (the light's flicker alone is less)
const STRIP_MODES := ["async 60", "async 24", "async 12"]  # the modes whose last second's kept as a picture

var host: Control  # the tent's scene: the camera goes in it
var stage: Control  # the tent: what's recorded
var keep_out: Callable = func(): return []  # -> what's never in a frame (as the snapshots')
## Tonight's stats (night_stats.gd recorder), filled in as it goes: "frames", "dropped" (old ones
## let go), "no_screen", "readback" ("sync" or "async"), "readback_us" (total), "most_readback_us",
## "frame_bytes", "held_bytes" (most at once), "fps", "size"; with the bench, "bench" (mode -> numbers).
var counts := {}
var fps := FPS
var async := true
var frames: Array[Image] = []  # oldest first
var stamps := PackedFloat64Array()  # each frame's time (seconds since the game started)
var size := Vector2i.ZERO
var heard := SoundRecorder.new()  # the game's sound, the last seconds of it, beside the frames

var _camera: SubViewport
var _rd: RenderingDevice
var _on := false
var _asked := false  # a frame asked for, to be read back once drawn
var _waiting := 0  # asynchronous read-backs not back yet
var _next_us := 0
var _keep_out_us := 0
var _last_us := 0
var _bench := false
var _mode := -1
var _mode_from_us := 0
var _samples := {}  # bench mode -> {"frame_ms", "main_gpu_ms", "readback_us", "diff": PackedFloat32Array, "same", "changed"}
var _strips := {}  # bench mode -> its picture saved already


## The frames' size for a stage: the art's pixels, rounded up.
static func size_for(stage_size: Vector2) -> Vector2i:
	return Vector2i(ceili(stage_size.x / PIXEL), ceili(stage_size.y / PIXEL))


## How many frames SECONDS holds at a rate.
static func held_for(rate: int) -> int:
	return maxi(ceili(SECONDS * rate), 1)


## Whether --recorder-bench was asked for.
static func bench_asked(args: PackedStringArray) -> bool:
	return args.has("--recorder-bench")


## A list of numbers summed up: how many, the mean, the 95th percentile and the most.
static func summary(values: PackedFloat32Array) -> Dictionary:
	if values.is_empty():
		return {"n": 0, "mean": 0.0, "p95": 0.0, "max": 0.0}
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for value in sorted:
		total += value
	return {"n": sorted.size(), "mean": total / sorted.size(), "p95": sorted[mini(int(sorted.size() * 0.95), sorted.size() - 1)], "max": sorted[-1]}


## Starts recording the stage (nothing without a screen: counted).
func start(scene: Control, tent: Control, kept_out: Callable, args: PackedStringArray = OS.get_cmdline_user_args()) -> void:
	host = scene
	stage = tent
	keep_out = kept_out
	size = size_for(tent.size)
	counts["size"] = "%dx%d" % [size.x, size.y]
	if not Snapshots.can_render():
		counts["no_screen"] = int(counts.get("no_screen", 0)) + 1
		DebugLog.say("Recorder", "not recording: no screen to record")
		return
	_bench = bench_asked(args)
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		async = false
	_camera = SubViewport.new()
	_camera.name = "RecorderCamera"
	_camera.size = size
	_camera.disable_3d = true
	_camera.world_2d = host.get_viewport().world_2d  # (the same scene as the window)
	_camera.canvas_cull_mask = Snapshots.IN_SHOT
	_camera.render_target_update_mode = SubViewport.UPDATE_DISABLED
	host.add_child(_camera)
	# (after add_child: the shared canvas is only the camera's once it's in the tree; see snapshots.gd)
	_camera.canvas_transform = Transform2D(0.0, Vector2.ONE / PIXEL, 0.0, -tent.get_global_rect().position / PIXEL)
	if _bench:
		RenderingServer.viewport_set_measure_render_time(_camera.get_viewport_rid(), true)
		RenderingServer.viewport_set_measure_render_time(host.get_viewport().get_viewport_rid(), true)
		_next_mode(Time.get_ticks_usec())
	else:
		_set_rate(fps, async)
	_on = true
	_last_us = Time.get_ticks_usec()
	RenderingServer.frame_post_draw.connect(_drawn)
	if not _bench:
		heard.counts = counts  # (counted with the frames: "heard_seconds", "anchored", "pairs")
		heard.start()
	DebugLog.say("Recorder", "recording the stage: %dx%d, %s%s" % [size.x, size.y,
		"the bench (%d modes, %d s each)" % [BENCH_MODES.size(), int(BENCH_SPELL)] if _bench else "%d a second" % fps,
		"" if async else ", read back synchronously"])


## Stops recording (the night's over): the frames are let go, the bench summed up.
func stop() -> void:
	if not _on:
		return
	_on = false
	if RenderingServer.frame_post_draw.is_connected(_drawn):
		RenderingServer.frame_post_draw.disconnect(_drawn)
	if is_instance_valid(_camera):
		_camera.queue_free()
	if _bench:
		counts["bench"] = bench_results()
		for line in bench_lines():
			DebugLog.say("Recorder", line)
	DebugLog.say("Recorder", "stopped: %d frames tonight, read back in %.2f ms each on average (most %.2f), %.1f MB held at most" % [int(counts.get("frames", 0)),
		float(counts.get("readback_us", 0)) / maxf(float(counts.get("frames", 0)), 1.0) / 1000.0, float(counts.get("most_readback_us", 0)) / 1000.0, float(counts.get("held_bytes", 0)) / 1048576.0])
	frames.clear()
	stamps.clear()
	heard.stop()


## A frame kept (the oldest let go past SECONDS' worth).
func keep(image: Image, at: float) -> void:
	frames.append(image)
	stamps.append(at)
	var most := held_for(fps)
	while frames.size() > most:
		frames.pop_front()
		stamps.remove_at(0)
		counts["dropped"] = int(counts.get("dropped", 0)) + 1
	counts["frames"] = int(counts.get("frames", 0)) + 1
	var bytes := image.get_data_size()
	counts["frame_bytes"] = bytes
	counts["held_bytes"] = maxi(int(counts.get("held_bytes", 0)), bytes * frames.size())


## The last seconds held (oldest first), as a replay would play them.
func last(seconds: float) -> Array[Image]:
	var out: Array[Image] = []
	if stamps.is_empty():
		return out
	var from := stamps[-1] - seconds
	for i in frames.size():
		if stamps[i] >= from:
			out.append(frames[i])
	return out


## The last seconds' frames' times (as last()'s frames, one each).
func last_stamps(seconds: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if stamps.is_empty():
		return out
	var from := stamps[-1] - seconds
	for stamp in stamps:
		if stamp >= from:
			out.append(stamp)
	return out


## The bench's numbers, by mode: frame time, the window's GPU time, the read-back, how much each
## frame differs from the one before, and how many of them something moved in (and how many not).
func bench_results() -> Dictionary:
	var out := {}
	for mode in _samples:
		var got: Dictionary = _samples[mode]
		out[mode] = {"frame_ms": summary(got["frame_ms"]), "main_gpu_ms": summary(got["main_gpu_ms"]),
			"readback_us": summary(got["readback_us"]), "diff": summary(got["diff"]),
			"changed": int(got["changed"]), "same": int(got["same"])}
	return out


## The bench as lines for the notes: a mode a line.
func bench_lines() -> Array:
	var lines := ["bench, %dx%d frames of %.0f KB (8 s: %d at 8 a second is %.1f MB, at 12 %.1f, at 30 %.1f, as RGB a quarter less):" % [size.x, size.y, size.x * size.y * 4 / 1024.0,
		held_for(8), held_for(8) * size.x * size.y * 4 / 1048576.0, held_for(12) * size.x * size.y * 4 / 1048576.0, held_for(30) * size.x * size.y * 4 / 1048576.0]]
	var results := bench_results()
	for mode in results:
		var got: Dictionary = results[mode]
		var frame: Dictionary = got["frame_ms"]
		var changed := int(got["changed"])
		var same := int(got["same"])
		lines.append("  %s: frame %.2f ms (95%% %.2f, most %.2f, %d frames) · window GPU %.2f ms · read-back %.0f us (most %.0f) · difference from the last %.2f (95%% %.2f) · moved in %d of %d" % [mode,
			float(frame["mean"]), float(frame["p95"]), float(frame["max"]), int(frame["n"]), float(got["main_gpu_ms"]["mean"]),
			float(got["readback_us"]["mean"]), float(got["readback_us"]["max"]), float(got["diff"]["mean"]), float(got["diff"]["p95"]), changed, changed + same])
	return lines


func _set_rate(rate: int, asynchronous: bool) -> void:
	if rate > 0 and rate != fps:
		fps = rate
	async = asynchronous and _rd != null
	counts["fps"] = fps
	counts["readback"] = "async" if async else "sync"


func _next_mode(now_us: int) -> void:
	_mode = (_mode + 1) % BENCH_MODES.size()
	_mode_from_us = now_us
	var mode: Array = BENCH_MODES[_mode]
	_set_rate(int(mode[1]), bool(mode[2]))
	if _mode > 0 or not _samples.is_empty():
		var ending: String = BENCH_MODES[(_mode - 1 + BENCH_MODES.size()) % BENCH_MODES.size()][0]
		if STRIP_MODES.has(ending) and not _strips.has(ending):
			_strips[ending] = save_strip(ending)
	frames.clear()  # (each mode its own frames: the differences compare like with like)
	stamps.clear()
	if not _samples.has(mode[0]):
		_samples[mode[0]] = {"frame_ms": PackedFloat32Array(), "main_gpu_ms": PackedFloat32Array(),
			"readback_us": PackedFloat32Array(), "diff": PackedFloat32Array(), "changed": 0, "same": 0}


func _bench_mode() -> Array:
	if _bench:
		return BENCH_MODES[_mode]
	return ["", fps, async]


func _counting(now_us: int) -> bool:
	return _bench and now_us - _mode_from_us >= int(BENCH_SETTLE * 1000000.0)


## Every frame, once it's drawn: time it, read back the frame asked for last time, ask for the next.
func _drawn() -> void:
	if not _on or not is_instance_valid(host) or not is_instance_valid(_camera):
		stop()
		return
	var now := Time.get_ticks_usec()
	var mode := _bench_mode()
	if _counting(now):
		var got: Dictionary = _samples[mode[0]]
		got["frame_ms"].append((now - _last_us) / 1000.0)
		got["main_gpu_ms"].append(RenderingServer.viewport_get_measured_render_time_gpu(host.get_viewport().get_viewport_rid()))
	_last_us = now
	if _bench and now - _mode_from_us >= int(BENCH_SPELL * 1000000.0):
		_asked = false
		_next_mode(now)
		mode = _bench_mode()
	if _asked:
		_asked = false
		_read_back(now)
	if int(mode[1]) <= 0:
		return
	if now >= _keep_out_us:
		_keep_out_us = now + int(KEEP_OUT_EVERY * 1000000.0)
		for item in keep_out.call():
			Snapshots.keep_out_of_shots(item)
	if now >= _next_us and _waiting == 0:
		var step := int(1000000.0 / fps)
		_next_us = _next_us + step if now - _next_us < step else now + step
		_camera.render_target_update_mode = SubViewport.UPDATE_ONCE
		_asked = true


func _read_back(now_us: int) -> void:
	var at := now_us / 1000000.0
	if async:
		var texture := RenderingServer.texture_get_rd_texture(_camera.get_texture().get_rid())
		var format: RDTextureFormat = null
		if texture.is_valid():
			format = _rd.texture_get_format(texture)
		if format != null and (format.format == RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM or format.format == RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB):
			_waiting += 1
			_rd.texture_get_data_async(texture, 0, _got.bind(at))
			return
		DebugLog.say("Recorder", "can't read the frames back asynchronously (%s): synchronously from now on" % ("no texture" if format == null else "format %d" % format.format))
		async = false
		counts["readback"] = "sync"
	var image := _camera.get_texture().get_image()
	if image != null and not image.is_empty():
		image.convert(Image.FORMAT_RGB8)
	_took(image, at, Time.get_ticks_usec() - now_us)


func _got(data: PackedByteArray, at: float) -> void:
	_waiting = maxi(_waiting - 1, 0)
	if not _on:
		return
	var from := Time.get_ticks_usec()
	var image: Image = null
	if data.size() == size.x * size.y * 4:
		image = Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data)
		image.convert(Image.FORMAT_RGB8)  # (a quarter less to hold: the stage has no see-through)
	_took(image, at, Time.get_ticks_usec() - from)


func _took(image: Image, at: float, cost_us: int) -> void:
	if image == null or image.is_empty():
		counts["failed"] = int(counts.get("failed", 0)) + 1
		return
	counts["readback_us"] = int(counts.get("readback_us", 0)) + cost_us
	counts["most_readback_us"] = maxi(int(counts.get("most_readback_us", 0)), cost_us)
	if _bench:
		var got: Dictionary = _samples[_bench_mode()[0]]
		if _counting(Time.get_ticks_usec()):
			got["readback_us"].append(float(cost_us))
		if not frames.is_empty():
			var diff := float(image.compute_image_metrics(frames[-1], false).get("mean", 0.0))
			got["diff"].append(diff)
			got["changed" if diff > MOVED else "same"] += 1
	keep(image, at)


## The last second of frames as one picture, a frame a row (logs/recorder/<when>_<mode>.png), to
## look at; its path, or "" if there's nothing to save.
func save_strip(mode: String) -> String:
	var clip := last(1.0)
	if clip.is_empty():
		return ""
	var columns := 2
	@warning_ignore("integer_division")
	var rows := (clip.size() + columns - 1) / columns
	var sheet := Image.create(size.x * columns, size.y * rows, false, Image.FORMAT_RGB8)
	for i in clip.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(clip[i], Rect2i(Vector2i.ZERO, size), Vector2i((i % columns) * size.x, (i / columns) * size.y))
	var folder := "res://logs/recorder/" if OS.has_feature("editor") else "user://logs/recorder/"
	make_folder(folder)
	var path := folder + "%s_%s.png" % [Time.get_datetime_string_from_system().replace(":", "").replace("T", "_"), mode.replace(" ", "")]
	if sheet.save_png(path) != OK:
		return ""
	DebugLog.say("Recorder", "the last second at %s: %s (%d frames)" % [mode, ProjectSettings.globalize_path(path), clip.size()])
	return path


## The pictures' folder, made if it isn't there, with a .gdignore so Godot doesn't import them.
static func make_folder(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	if not FileAccess.file_exists(folder + ".gdignore"):
		var ignore := FileAccess.open(folder + ".gdignore", FileAccess.WRITE)
		if ignore != null:
			ignore.close()
