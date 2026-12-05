extends RefCounted
## A shared moment's video (Stage 5 of the instant replays: docs/mockups/share.html): MP4 with its
## sound, made by ffmpeg (python tools/get_ffmpeg.py) for bar/share.gd. Each piece (a beat: its
## frames in the order the video shows them, at the art's own pixels, and its words) is written as
## small pictures, scaled up by whole pixels by ffmpeg with its words laid over them (drawn once by
## the game: ui/share_frame.gd, on nothing), each with its own sound: what was heard while its
## frames were (bar/sound_recorder.gd), slowed and backwards as they are, the stamp's under a
## freeze's hold; then the end card with its ta-da; the pieces joined (rules/share.gd's arguments).
## ffmpeg runs as its own process, the game never waiting on it.

const Share = preload("res://scripts/rules/share.gd")
const ShareFrame = preload("res://scripts/ui/share_frame.gd")
const DebugLog = preload("res://scripts/debug_log.gd")
const SoundRecorder = preload("res://scripts/bar/sound_recorder.gd")

var ffmpeg := ""  # ffmpeg.exe's path
var work := ""  # a folder of its own for the pieces (emptied after)
## (frame: Control, room: Vector2i) -> Image: draws a frame off screen (bar/share.gd's).
var capture: Callable
## (args: PackedStringArray) -> bool: runs ffmpeg, true once it's finished (tests give their own).
var run: Callable
var why := ""  # why the last one failed, if it did


func _init() -> void:
	run = _run


## Makes the video at out (tall: 9:16) from pieces ([{"frames": [Image], "parts": the words,
## "audio": {"samples", "rate", "speed", "reverse"} (what was heard, or none), "sound": a game
## sound's name under it (or "")}]), each with its own sound (silence if none), then the end card
## with its ta-da. Whether it's there after.
func make(pieces: Array, tall: bool, out: String) -> bool:
	why = ""
	DirAccess.make_dir_recursive_absolute(work)
	var stub := "t" if tall else "w"
	var made: Array = []
	for p in pieces.size():
		var frames: Array = pieces[p]["frames"]
		if frames.is_empty():
			continue
		var first: Image = frames[0]
		var rect := Rect2i(Vector2i.ZERO, first.get_size())
		var times := 1
		if tall:
			rect = Share.square(first.get_size())
			times = Share.times(rect.size, Vector2i(Share.TALL.x, Share.TALL.x))
		else:
			var fit := Share.cover(first.get_size(), Share.WIDE)
			rect = fit["rect"]
			times = int(fit["times"])
		var piece_name := "%s%d" % [stub, p]
		for k in frames.size():
			(frames[k] as Image).get_region(rect).save_png(work.path_join("%s_%04d.png" % [piece_name, k]))
		var parts: Dictionary = (pieces[p]["parts"] as Dictionary).duplicate()
		parts["overlay"] = true
		var words := ShareFrame.new()
		words.setup(parts, tall)
		var drawn: Image = await capture.call(words, Share.TALL if tall else Share.WIDE)
		if is_instance_valid(words):
			words.queue_free()
		if drawn == null or drawn.is_empty():
			why = "no screen to draw on"
			return false
		drawn.save_png(work.path_join(piece_name + "_words.png"))
		var heard := ""
		var heard_rate := Share.AUDIO_RATE
		var speed := 1.0
		var reverse := false
		var audio: Dictionary = pieces[p].get("audio", {})
		if not audio.is_empty() and not (audio["samples"] as PackedVector2Array).is_empty():
			heard = work.path_join(piece_name + "_heard.wav")
			heard_rate = int(audio["rate"])
			if SoundRecorder.as_wav(SoundRecorder.pcm16(audio["samples"]), heard_rate).save_to_wav(heard) != OK:
				heard = ""
			speed = float(audio.get("speed", 1.0))
			reverse = bool(audio.get("reverse", false))
		elif str(pieces[p].get("heard_file", "")) != "":  # (a sound already kept as a WAV: a 3am clip's film's)
			heard = str(pieces[p]["heard_file"])
			heard_rate = _wav_rate(heard)
		elif str(pieces[p].get("sound", "")) != "":
			heard = _sound(str(pieces[p]["sound"]))
			heard_rate = _rate_of(str(pieces[p]["sound"]))
		var piece := work.path_join(piece_name + ".mp4")
		var seconds := frames.size() / float(Share.VIDEO_FPS)
		if not await _ffmpeg(Share.piece_args(work.path_join(piece_name + "_%04d.png"), work.path_join(piece_name + "_words.png"), times, tall, piece, seconds,
				heard, heard_rate, speed, reverse), piece):
			return false
		made.append(piece)
	if made.is_empty():
		why = "no frames"
		return false
	var end := ShareFrame.new()
	end.setup_end(tall)
	var card: Image = await capture.call(end, Share.TALL if tall else Share.WIDE)
	if is_instance_valid(end):
		end.queue_free()
	if card != null and not card.is_empty():
		card.save_png(work.path_join(stub + "_end.png"))
		var piece := work.path_join(stub + "_end.mp4")
		if await _ffmpeg(Share.still_args(work.path_join(stub + "_end.png"), Share.END_SECONDS, piece, _sound(Share.END_SOUND), _rate_of(Share.END_SOUND)), piece):
			made.append(piece)
	var listed := work.path_join(stub + "_pieces.txt")
	var list := FileAccess.open(listed, FileAccess.WRITE)
	if list == null:
		why = "couldn't write the pieces' list"
		return false
	list.store_string(Share.concat_list(made))
	list.close()
	return await _ffmpeg(Share.concat_args(listed, out), out)


## Lets the pieces go.
func clean() -> void:
	for file in DirAccess.get_files_at(work):
		DirAccess.remove_absolute(work.path_join(file))
	DirAccess.remove_absolute(work)


func _ffmpeg(args: PackedStringArray, out: String) -> bool:
	if not await run.call(args) or not FileAccess.file_exists(out) or FileAccess.get_file_as_bytes(out).is_empty():
		why = "ffmpeg didn't make %s" % out.get_file()
		DebugLog.say("Share", "ffmpeg failed: %s" % " ".join(args))
		return false
	return true


## A sound of the game's (sounds/<sound>.wav) written out where ffmpeg can read it; "" if none.
func _sound(sound: String) -> String:
	var path := work.path_join("sound_%s.wav" % sound)
	if FileAccess.file_exists(path):
		return path
	var stream := load("res://sounds/%s.wav" % sound) as AudioStreamWAV
	if stream == null or stream.save_to_wav(path) != OK:
		return ""
	return path


## A game sound's samples a second ("" or none: the mix's).
func _rate_of(sound: String) -> int:
	if not ResourceLoader.exists("res://sounds/%s.wav" % sound):
		return Share.AUDIO_RATE
	var stream := load("res://sounds/%s.wav" % sound) as AudioStreamWAV
	if stream == null:
		return Share.AUDIO_RATE
	return stream.mix_rate


## A WAV file's samples a second, from its header (Share.AUDIO_RATE if it can't be read).
static func _wav_rate(path: String) -> int:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 28:
		return Share.AUDIO_RATE
	file.seek(24)
	var rate := int(file.get_32())
	return rate if rate > 0 else Share.AUDIO_RATE


## ffmpeg as its own process (no window), waited on without the game waiting.
func _run(args: PackedStringArray) -> bool:
	if ffmpeg == "" or not FileAccess.file_exists(ffmpeg):
		return false
	var pid := OS.create_process(ffmpeg, args)
	if pid <= 0:
		return false
	var tree := Engine.get_main_loop() as SceneTree
	while OS.is_process_running(pid):
		await tree.create_timer(0.05, true, false, true).timeout
	return true
